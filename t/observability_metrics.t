use strict;
use warnings;
use Test::More;
use MySite::Observability;
use MySite::Observability::Store::Memcached;

{
    package Local::Cache;
    sub get { $_[0]->{$_[1]} }
    sub incr {
        my ($self, $key, $delta) = @_;
        die "invalid delta" unless $delta =~ /^\d+$/;
        return undef unless exists $self->{$key};
        return $self->{$key} += $delta;
    }
    sub add {
        my ($self, $key, $value) = @_;
        $self->{$key} = 7 if $key eq 'race'; # concurrent initializer
        return 0 if exists $self->{$key};
        $self->{$key} = $value;
        return 1;
    }
}

my $cache = bless {}, 'Local::Cache';
my $store = MySite::Observability::Store::Memcached->new(
    server => 'unused', namespace_metrics => 'test',
);
my $obs = MySite::Observability->new(store => $store);
{
    no warnings 'redefine';
    local *MySite::Observability::Store::Memcached::_build_client = sub { $cache };
    is $store->inc('race', 3), 10, 'retry after concurrent initialization';
}

sub query {
    $obs->event(domain => 'database', action => 'query', duration_ms => shift);
}
query($_) for (0, 0.125, 1, 1.001, 100, 101);
my $out = $obs->prometheus_export;
my @bins = $out =~ /^mysite_db_query_duration_ms_bucket\{le="[^"]+"\} (\d+)$/mg;
is_deeply \@bins, [3,4,4,4,4,5,6], 'inclusive boundaries and overflow';
like $out, qr/^mysite_db_query_duration_ms_sum 203\.126$/m, 'fractional milliseconds';
like $out, qr/^mysite_db_query_duration_ms_count 6$/m, 'count matches infinity';
like $out, qr/^mysite_db_queries_total 6$/m, 'same timed total';
query(undef);
$out = $obs->prometheus_export;
like $out, qr/^mysite_db_queries_total 7$/m, 'untimed query counted';
like $out, qr/^mysite_db_query_duration_ms_count 6$/m, 'no invented duration';

$obs->event(domain => 'template', action => 'render',
    duration_ms => 42, duration_self_ms => 12);
$out = $obs->prometheus_export;
like $out, qr/^mysite_template_render_total 1$/m, 'self time does not double count';
like $out, qr/^mysite_template_render_self_duration_ms_sum 12$/m, 'self time';
for my $action (qw(hits missing stale render_errors)) {
    my $name = "mysite_html_${action}_total";
    like $obs->prometheus_export, qr/^$name 0$/m, "$name starts at zero";
    $obs->event(domain => 'article_html', action => $action);
    like $obs->prometheus_export, qr/^$name 1$/m, "$name incremented";
}
done_testing;
