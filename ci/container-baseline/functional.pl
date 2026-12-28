use strict;
use warnings;
use utf8;
use Test::More;
use LWP::UserAgent;
use HTTP::Cookies;
use HTTP::Request::Common qw(POST);
use JSON::PP qw(encode_json decode_json);
use URI;
use File::Temp qw(tempdir);
use DBI;
use Imager;
use Image::ExifTool;

my $base = 'http://127.0.0.1:5000';
sub client { LWP::UserAgent->new(timeout => 15, max_redirect => 0, cookie_jar => HTTP::Cookies->new) }
sub json_post {
    my ($ua, $path, $data) = @_;
    return $ua->post($base . $path, Content_Type => 'application/json', Content => encode_json($data));
}
sub json_body {
    my ($r, $label) = @_;
    my $j = eval { decode_json($r->content) };
    ok(ref($j) eq 'HASH', "$label: valid JSON") or diag($r->status_line);
    return ref($j) eq 'HASH' ? $j : {};
}
sub login {
    my ($ua, $code) = @_;
    my $start = $ua->get("$base/auth/google");
    is($start->code, 302, "$code: OAuth redirect");
    my $uri = URI->new($start->header('Location') // '');
    is($uri->host // '', 'fixture-identity', "$code: local identity provider");
    my %q = $uri->query_form;
    is($q{client_id}, 'ci-fixture-client', "$code: dummy client");
    ok($q{state}, "$code: state generated and cookie session created") or BAIL_OUT('OAuth state unavailable');
    my $bad = $ua->get("$base/auth/callback/google?code=$code&state=wrong");
    is($bad->code, 400, "$code: wrong OAuth state rejected");
    my $callback = $ua->get("$base/auth/callback/google?code=$code&state=$q{state}");
    is($callback->code, 302, "$code: callback exchanges local token and userinfo");
    like($callback->header('Location') // '', qr{/user/login/ok$}, "$code: callback redirects to login completion");
    my $done = $ua->get("$base/user/login/ok");
    is($done->code, 302, "$code: session login completes");
}

my $anon = client();
my $admin = client();
my $visitor = client();
my $db = DBI->connect('dbi:SQLite:dbname=/app/db/mysite.sqlite', '', '', { RaiseError => 1, sqlite_unicode => 1 });
my $initial = $db->selectrow_array('SELECT COUNT(*) FROM article');
is($anon->get("$base/article/new")->code, 401, 'anonymous new article page denied');
is($anon->get("$base/article/edit/1")->code, 401, 'anonymous edit page denied');
is(json_post($anon, '/article/add', {title => 'Denied', categoryid => 1})->code, 401, 'anonymous create denied');
is(json_post($anon, '/article/update/content/1', {value => 'Denied'})->code, 401, 'anonymous update denied');
is($anon->get("$base/api/upload-image-config")->code, 401, 'anonymous upload config denied');
is($anon->post("$base/api/upload-image")->code, 401, 'anonymous upload denied');
is($db->selectrow_array('SELECT COUNT(*) FROM article'), $initial, 'anonymous write did not create article');

login($visitor, 'fixture-visitor');
is($visitor->get("$base/article/new")->code, 403, 'visitor creation page denied');
is(json_post($visitor, '/article/update/content/1', {value => 'Denied'})->code, 403, 'visitor cannot modify someone else article');
is($db->selectrow_array('SELECT COUNT(*) FROM article_content WHERE articleid=1'), 1, 'denied writes did not change content versions');

login($admin, 'fixture-admin');
is($admin->get("$base/article/new")->code, 200, 'admin may open create page');
is($admin->get("$base/article/edit/1")->code, 200, 'admin may open edit page');

my $keyword_path = "$base/keyword/fixture";
my $keyword_source = $db->selectrow_array('SELECT abstract FROM keyword WHERE keyword_id=1');
is($anon->post("$keyword_path/abstract", [abstract => 'Denied'])->code, 401, 'anonymous keyword edit denied');
is($visitor->post("$keyword_path/abstract", [abstract => 'Denied'])->code, 403, 'visitor keyword edit denied');
unlike($visitor->get($keyword_path)->decoded_content, qr{id="keyword-abstract"}, 'visitor sees no edit form');
my $keyword_form = $admin->get($keyword_path);
is($keyword_form->code, 200, 'admin opens keyword page');
my ($csrf) = $keyword_form->decoded_content =~ /name="csrf_token" value="([a-f0-9]{64})"/;
ok($csrf, 'keyword edit form has a session token') or BAIL_OUT('Keyword edit token unavailable');
is($admin->post("$keyword_path/abstract", [abstract => 'Denied'])->code, 403, 'missing CSRF token rejected');
is($admin->post("$keyword_path/abstract", [abstract => 'Denied', csrf_token => 'wrong'])->code, 403, 'wrong CSRF token rejected');
is($db->selectrow_array('SELECT abstract FROM keyword WHERE keyword_id=1'), $keyword_source, 'denied writes preserve source');
my $saved_keyword = $admin->post("$keyword_path/abstract", [abstract => '**CI keyword update**', csrf_token => $csrf]);
is($saved_keyword->code, 303, 'keyword saved with redirect');
like($saved_keyword->header('Location') // '', qr{/keyword/fixture$}, 'redirect to keyword');
is($db->selectrow_array('SELECT abstract FROM keyword WHERE keyword_id=1'), '**CI keyword update**', 'keyword Markdown persisted');
like($db->selectrow_array('SELECT abstract_html FROM keyword WHERE keyword_id=1'), qr{<strong>CI keyword update</strong>}, 'keyword HTML rendered on save');
like($anon->get($keyword_path)->decoded_content, qr{<strong>CI keyword update</strong>}, 'updated public abstract');
$db->do(q{UPDATE keyword SET abstract_html='<p>Stored keyword marker</p>' WHERE keyword_id=1});
like($anon->get($keyword_path)->decoded_content, qr{Stored keyword marker}, 'current keyword HTML read without rerender');
$db->do('UPDATE keyword SET abstract_render_version=0 WHERE keyword_id=1');
like($anon->get($keyword_path)->decoded_content, qr{<strong>CI keyword update</strong>}, 'stale keyword HTML repaired');
is($admin->post("$keyword_path/abstract", [abstract => '', csrf_token => $csrf])->code, 303, 'clear keyword abstract');
is($db->selectrow_array('SELECT abstract_html FROM keyword WHERE keyword_id=1'), '', 'empty HTML persisted');
unlike($anon->get($keyword_path)->decoded_content, qr{class="keyword_abstract"}, 'cleared abstract not displayed');
my $created = json_post($admin, '/article/add', {title => 'CI test article', categoryid => 1});
is($created->code, 201, 'admin creates article');
my $id = json_body($created, 'created article')->{article_id};
ok($id && $id != 1, 'new article id') or BAIL_OUT('Cannot test article writes');
is($db->selectrow_array('SELECT title FROM article WHERE article_id=?', undef, $id), 'CI test article', 'new title persisted through DBIx');

my $markdown = <<'MD';
## CI rendering
Unicode: café en €.
**CI bold**

[Fixture link](https://example.invalid){target="_blank"}

| alpha | beta |
|-------|------|
| cell  | value |

~~~perl
print "fixture";
~~~

~~~mermaid
graph TD
  A --> B
~~~
MD
my $update = json_post($admin, "/article/update/content/$id", {value => $markdown});
is($update->code, 200, 'admin saves Markdown');
is(json_body($update, 'content update')->{version}, 1, 'initial content version saved');
my $next = json_post($admin, "/article/update/content/$id", {value => "$markdown\nSecond version"});
is($next->code, 200, 'admin saves second content version');
is(json_body($next, 'second update')->{version}, 2, 'revision incremented');
is($db->selectrow_array('SELECT COUNT(*) FROM article_content WHERE articleid=?', undef, $id), 2, 'both revisions preserved in SQLite');
is($db->selectrow_array('SELECT COUNT(*) FROM article_content WHERE articleid=? AND body_html IS NOT NULL AND render_version IS NOT NULL', undef, $id), 2, 'HTML saved for both revisions before GET');
is(json_post($admin, "/article/update/abstract/$id", {value => '**CI summary**'})->code, 200, 'save abstract');
like($db->selectrow_array('SELECT abstract_html FROM article WHERE article_id=?', undef, $id), qr{<strong>CI summary</strong>}, 'abstract rendered on save');
is($db->selectrow_array('SELECT COUNT(*) FROM article_content WHERE articleid=?', undef, $id), 2, 'abstract leaves body versions alone');
is(json_post($admin, "/article/update/abstract_html/$id", {value => 'ignored'})->code, 400, 'cannot submit derived HTML');
my $slug = $db->selectrow_array('SELECT slug FROM article WHERE article_id=?', undef, $id);
my $view = $anon->get("$base/article/$slug");
is($view->code, 200, 'new article renders over HTTP');
my $html = $view->decoded_content;
like($html, qr{café en €}, 'Unicode preserved in HTML');
like($html, qr{<strong>CI bold</strong>}, 'Markdown bold');
like($html, qr{<a\b(?=[^>]*\bhref="https://example\.invalid")(?=[^>]*\btarget="_blank")[^>]*>\s*Fixture\s+link\s*</a>}, 'link attributes preserved');
like($html, qr{<table\b}, 'Markdown table');
like($html, qr{class="[^"]*sourceCode}, 'highlighted code block');
like($html, qr{<pre class="mermaid">.*?A --(?:>|&gt;) B.*?</pre>}s, 'Mermaid post-processing');
like($html, qr{Second version}, 'latest content displayed');
$db->do(q{UPDATE article_content SET body_html='<p>Stored marker</p>' WHERE articleid=? AND version=2}, undef, $id);
like($admin->get("$base/article/$slug")->decoded_content, qr/Stored marker/, 'current HTML used directly');
$db->do('UPDATE article_content SET render_version=0 WHERE articleid=? AND version=2', undef, $id);
like($admin->get("$base/article/$slug")->decoded_content, qr/Second version/, 'stale body repaired');
$db->do('UPDATE article SET abstract_html=NULL WHERE article_id=1');
my $listing = $admin->get("$base/article/list");
is($listing->code, 200, 'list renders legacy abstract');
like($listing->decoded_content, qr{<strong>CI summary</strong>}, 'list shows rendered abstract');
like($db->selectrow_array('SELECT abstract_html FROM article WHERE article_id=1'), qr/Synthetic article/, 'list repaired missing abstract');
is(json_post($admin, "/article/update/abstract/$id", {value => ''})->code, 200, 'clear abstract');
is($db->selectrow_array('SELECT abstract_html FROM article WHERE article_id=?', undef, $id), '', 'no stale abstract');
is(json_post($admin, "/article/update/content/$id", {value => '   '})->code, 400, 'empty content rejected');

my $cfg = $admin->get("$base/api/upload-image-config");
is($cfg->code, 200, 'authenticated upload config');
ok(json_body($cfg, 'upload config')->{max_size}, 'upload limit present');
my $dir = tempdir(CLEANUP => 1);
my $jpg = "$dir/fixture.jpg";
my $img = Imager->new(xsize => 1024, ysize => 512, channels => 3);
$img->box(filled => 1, color => 'red');
ok($img->write(file => $jpg, type => 'jpeg'), 'synthetic image generated') or BAIL_OUT($img->errstr);
my $upload = $admin->request(POST "$base/api/upload-image", Content_Type => 'form-data',
    Content => [image => [$jpg, 'fixture.jpg', Content_Type => 'image/jpeg']]);
is($upload->code, 200, 'multipart image upload');
my $url = json_body($upload, 'image upload')->{url};
ok($url && $url =~ m{^/images/site/\d{4}/\d{2}/\d+_\d+\.jpg$}, 'safe generated image URL') or BAIL_OUT('No valid uploaded image');
my $path = '/app/public' . $url;
ok(-s $path, 'original persisted to mounted volume');
my $thumb = $path =~ s/\.jpg$/_thumb.jpg/r;
my $decoded = Imager->new;
ok($decoded->read(file => $thumb), 'thumbnail readable');
is($decoded->getwidth, 400, 'thumbnail width');
is($decoded->getheight, 200, 'thumbnail aspect ratio');
ok(-s ($path =~ s/\.jpg$/.webp/r), 'WebP derivative on mounted volume');
ok(-s ($thumb =~ s/\.jpg$/.webp/r), 'WebP thumbnail on mounted volume');
ok(-s ($path =~ s/\.jpg$/.json/r), 'metadata JSON persisted');
my $info = Image::ExifTool::ImageInfo($path);
ok($info->{Copyright}, 'copyright metadata present');
is($anon->get("$base$url")->code, 200, 'uploaded image served');
my $badfile = "$dir/bad.jpg";
open my $fh, '>', $badfile or die $!;
print {$fh} 'not an image';
close $fh;
is($admin->request(POST "$base/api/upload-image", Content_Type => 'form-data',
    Content => [image => [$badfile, 'bad.jpg', Content_Type => 'image/jpeg']])->code, 400, 'invalid image rejected');

is($admin->get("$base/user/logout")->code, 302, 'logout');
is($admin->get("$base/article/new")->code, 401, 'logged-out session no longer authorized');
is($db->selectrow_array('PRAGMA integrity_check'), 'ok', 'fixture SQLite integrity after writes');
$db->disconnect;
done_testing;
