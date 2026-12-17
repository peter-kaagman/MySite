use strict;
use warnings;

use Test::More;
use Template;
use JSON::PP qw(decode_json);
use FindBin;

my $tt = Template->new({
    INCLUDE_PATH => "$FindBin::Bin/../views",
    START_TAG    => '<%',
    END_TAG      => '%>',
    PRE_CHOMP    => 1,
});

my $date = '2026-12-17T12:00:00Z';

for my $public (0, 1) {
    for my $keyword_count (0, 1, 2) {
        for my $modified (0, 1) {
            for my $published (0, 1) {
                subtest "public=$public keywords=$keyword_count modified=$modified published=$published" => sub {
                    my @keywords = map { { title => "Keyword $_" } } 1 .. $keyword_count;
                    my $html = '';
                    my $ok = $tt->process('seo/article.tt', {
                        base_url => 'https://example.com',
                        path => '/article/test',
                        article => {
                            title => 'Test article',
                            meta_title => 'Test SEO title',
                            meta_description => 'Test description',
                            authorid => {
                                name => 'Peter',
                                has_public_profile => $public,
                            },
                            categoryid => { logo => '/images/logo.png' },
                            keywords => $keyword_count ? \@keywords : undef,
                            created => $published ? $date : undef,
                        },
                        latest_content => {
                            created => $modified ? $date : undef,
                        },
                        breadcrumbs => [
                            { url => '/', name => 'Home' },
                            { url => '/article/test', name => 'Test article' },
                        ],
                        datetime_to_machine => sub { return $_[0] },
                    }, \$html);

                    ok($ok, 'template renders') or do {
                        diag($tt->error);
                        return;
                    };

                    my ($json) = $html =~ m{<script type="application/ld\+json">\s*(.*?)\s*</script>}s;
                    ok(defined $json, 'JSON-LD script present') or return;

                    my $data = eval { decode_json($json) };
                    ok(defined $data, 'JSON-LD is valid JSON') or do {
                        diag($@);
                        return;
                    };

                    my ($website, $person, $breadcrumb, $article) = @{$data->{'@graph'}};
                    is($website->{url}, 'https://example.com/', 'website URL');
                    is(!!exists $person->{url}, !!$public, 'optional profile URL');
                    is(scalar @{$breadcrumb->{itemListElement}}, 2, 'both breadcrumbs present');
                    if ($keyword_count) {
                        is_deeply($article->{keywords}, [map { $_->{title} } @keywords], 'keywords preserved');
                    } else {
                        ok(!exists $article->{keywords}, 'keywords omitted');
                    }
                    is($article->{dateModified}, $modified ? $date : undef, 'optional modification date');
                    is($article->{datePublished}, $published ? $date : undef, 'optional publication date');
                };
            }
        }
    }
}

done_testing;
