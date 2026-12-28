package MySite::RenderedContent;
use strict;
use warnings;
use File::Temp ();
use HTML::Entities qw(encode_entities);
use Exporter 'import';
our @EXPORT_OK = qw(pandoc rendered_fields read_html display_html is_current);

# Bump when Pandoc, its options or our HTML post-processing change.
use constant RENDER_VERSION => 1;
my %columns = (
    content  => [qw(body_html render_version)],
    abstract => [qw(abstract_html abstract_render_version)],
);

sub pandoc {
    my ($source) = @_;
    return '' unless length($source // '');
    my $input = File::Temp->new;
    my $path = $input->filename;
    binmode $input, ':encoding(UTF-8)';
    print {$input} $source or die "Cannot write Pandoc input: $!";
    close $input or die "Cannot close Pandoc input: $!";
    open my $out, '-|', 'pandoc', '-f', 'markdown+link_attributes', '-t', 'html', $path
        or die "Cannot start Pandoc: $!";
    binmode $out, ':encoding(UTF-8)';
    local $/;
    my $html = <$out>;
    my $ok = close $out;
    my $status = $?;
    # File::Temp removes the input when it goes out of scope.
    die "Pandoc failed (status $status)\n" unless $ok;
    die "Incomplete Pandoc I/O\n" unless defined $html;

    # The browser reads textContent. Keep markup escaped inside pre.
    $html =~ s{<pre><code class="language-mermaid">(.*?)</code></pre>}{<pre class="mermaid">$1</pre>}gsi;
    $html =~ s{<pre class="mermaid"><code>(.*?)</code></pre>}{<pre class="mermaid">$1</pre>}gsi;
    return $html;
}

sub rendered_fields {
    my ($field, $source, $render) = @_;
    my ($html, $version) = @{$columns{$field} or die "Unknown source field"};
    my $value = length($source // '') ? $render->($source) : '';
    die "Missing rendered HTML\n" unless defined $value;
    return { $html => $value, $version => RENDER_VERSION };
}

sub is_current {
    my ($row, $field) = @_;
    my ($html, $version) = @{$columns{$field} or die "Unknown source field"};
    return defined($row->get_column($html))
        && ($row->get_column($version) // 0) == RENDER_VERSION;
}

# Only web requests may degrade gracefully. Batch repairs must report failures.
sub display_html {
    my ($row, $field, $render, $report) = @_;
    my ($html) = @{$columns{$field} or die "Unknown source field"};
    my $stored = $row->get_column($html);
    if (is_current($row, $field)) {
        $report->('hits');
        return $stored;
    }
    $report->(defined $stored ? 'stale' : 'missing');
    my $value = eval { read_html($row, $field, $render) };
    my $error = $@;
    return $value unless length $error;

    $report->('repair_failed', $error);
    return $stored if defined $stored;
    return encode_entities($row->get_column($field) // '');
}

sub read_html {
    my ($row, $field, $render) = @_;
    my ($html, $version) = @{$columns{$field} or die "Unknown source field"};
    return $row->get_column($html) if is_current($row, $field);

    my $source = $row->get_column($field);
    my $fields = rendered_fields($field, $source, $render);
    my $rs = $row->result_source->resultset;
    # Compare-and-set. Never attach HTML to an edited source or replace
    # another worker's repair. No write transaction spans a Pandoc call.
    my $updated = $rs->search({
        %{$row->ident_condition},
        $field   => $source,
        $version => $row->get_column($version),
        $html    => $row->get_column($html),
    })->update($fields);
    unless ($updated > 0) {
        my $fresh = $rs->search($row->ident_condition, {
            columns => [$html, $version],
        })->first;
        return $fresh->get_column($html) if $fresh && is_current($fresh, $field);
        die "Source changed during HTML repair\n";
    }
    return $fields->{$html};
}

1;
