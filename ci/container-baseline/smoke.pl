use strict;
use warnings;
use Test::More;
use LWP::UserAgent;
use JSON::PP qw(decode_json);
use File::Temp qw(tempdir);
use DBI;
use Imager;
use Image::ExifTool;

my $ua = LWP::UserAgent->new(timeout => 10, max_redirect => 0);
my $base = 'http://127.0.0.1:5000';

sub request_ok {
    my ($path) = @_;
    my $r = $ua->get($base . $path);
    is($r->code, 200, "GET $path");
    return $r;
}

my $health = request_ok('/health');
my $health_json = eval { decode_json($health->decoded_content) };
ok($health_json && $health_json->{status} eq 'ok', 'health JSON');
like(request_ok('/')->decoded_content, qr{<strong>Baseline home marker</strong>}, 'SQLite landing page and Pandoc rendering');
request_ok('/article/list');
my $keyword_page = request_ok('/keyword/fixture')->decoded_content;
like($keyword_page, qr{<h1>Fixture keyword</h1>}, 'keyword heading');
like($keyword_page, qr{<strong>Fixture keyword summary</strong>.*?/article/fixture-article}s, 'rendered keyword introduction before article list');
unlike($keyword_page, qr{id="keyword-abstract"}, 'public page has no edit form');
my $empty_page = request_ok('/keyword/empty-keyword')->decoded_content;
like($empty_page, qr{<h1>Empty keyword</h1>}, 'empty keyword still has a heading');
unlike($empty_page, qr{class="keyword_abstract"}, 'empty abstract has no placeholder');
is($ua->get("$base/keyword/deleted-keyword")->code, 404, 'removed keyword returns 404');
my $redirect = $ua->get("$base/articles");
is($redirect->code, 301, 'legacy articles route redirects');
like($redirect->header('Location') // '', qr{/article/list$}, 'redirect target');
my $article = request_ok('/article/fixture-article')->decoded_content;
like($article, qr{<strong>Baseline article marker</strong>}, 'article Markdown rendering');
my ($ld) = $article =~ m{<script type="application/ld\+json">\s*(.*?)\s*</script>}s;
ok(defined($ld) && eval { decode_json($ld); 1 }, 'article JSON-LD parses');
my $sitemap = request_ok('/sitemap.xml')->decoded_content;
like($sitemap, qr{fixture-article}, 'sitemap includes fixture article');
my @keyword_urls = $sitemap =~ m{<loc>[^<]+/keyword/fixture</loc>}g;
is(scalar @keyword_urls, 1, 'sitemap includes active keyword exactly once');
unlike($sitemap, qr{/keyword/empty-keyword</loc>}, 'sitemap excludes keyword without articles');
unlike($sitemap, qr{/keyword/deleted-keyword</loc>}, 'sitemap excludes removed keyword');
like($sitemap, qr{<loc>[^<]+/keyword/fixture</loc>\s*</url>}, 'keyword has no invented lastmod');
request_ok('/metrics');

my $db = DBI->connect('dbi:SQLite:dbname=/app/db/mysite.sqlite', '', '', { RaiseError => 1 });
is($db->selectrow_array('SELECT title FROM article WHERE article_id=1'), 'Fixture article', 'SQLite fixture via DBI');
like($db->selectrow_array('SELECT abstract_html FROM keyword WHERE keyword_id=1'), qr{<strong>Fixture keyword summary</strong>}, 'keyword HTML repaired and stored');
ok($db->selectrow_array('SELECT abstract_render_version FROM keyword WHERE keyword_id=1'), 'keyword render version stored');
$db->disconnect;

my $dir = tempdir(CLEANUP => 1);
for my $format (qw(jpeg png gif webp)) {
    my $img = Imager->new(xsize => 16, ysize => 16, channels => 3);
    $img->box(filled => 1, color => 'red');
    my $file = "$dir/test.$format";
    ok($img->write(file => $file, type => $format), "$format encode") or diag($img->errstr);
    my $decoded = Imager->new;
    ok($decoded->read(file => $file, type => $format), "$format decode") or diag($decoded->errstr);
    is($decoded->getwidth, 16, "$format width");
    my $metadata = Image::ExifTool::ImageInfo($file);
    ok($metadata->{FileType}, "$format metadata read");
}
done_testing;
