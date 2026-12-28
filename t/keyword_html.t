use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use FindBin;
use MySite::Schema;
use MySite::RenderedContent qw(pandoc rendered_fields read_html display_html is_current);

my $root = "$FindBin::Bin/..";
my $file = tempdir(CLEANUP => 1) . '/legacy.sqlite';
my $schema = MySite::Schema->connect("dbi:SQLite:dbname=$file", '', '',
    { sqlite_unicode => 1, RaiseError => 1 });
my $db = $schema->storage->dbh;
$db->do(q{CREATE TABLE keyword (
    keyword_id INTEGER PRIMARY KEY, title TEXT NOT NULL,
    created TIMESTAMP DEFAULT current_timestamp, slug TEXT UNIQUE)});
$db->do(q{INSERT INTO keyword (keyword_id,title,slug) VALUES
    (1,'One','one'), (2,'Two','two')});
$db->do(q{CREATE TABLE article_keyword (
    articleid INTEGER NOT NULL, keywordid INTEGER NOT NULL REFERENCES keyword(keyword_id))});
$db->do('INSERT INTO article_keyword VALUES (42,1)');

open my $patch, '<', "$root/db_patches/007_keyword_abstract.sql" or die $!;
my $sql = do { local $/; <$patch> };
close $patch;
$db->do($_) for grep { /\S/ } split /;/, $sql;

my $rs = $schema->resultset('Keyword');
my $one = $rs->find(1);
is($one->abstract, '', 'existing keyword defaults to empty abstract');
is($one->slug, 'one', 'existing slug preserved');
is($db->selectrow_array('SELECT keywordid FROM article_keyword WHERE articleid=42'), 1,
   'existing article relationship preserved');
ok(!defined $one->abstract_html, 'legacy HTML is initially missing');

my $source = '**First** café';
$one->update({abstract => $source, %{rendered_fields('abstract', $source, \&pandoc)}});
$one = $rs->find(1);
is($one->abstract, $source, 'source persisted unchanged');
like($one->abstract_html, qr{<strong>First</strong> café}, 'stored rendered HTML');
ok(is_current($one, 'abstract'), 'render version current');
my @events;
my $report = sub { push @events, $_[0] };
is(display_html($one, 'abstract', sub { die 'unexpected render' }, $report),
   $one->abstract_html, 'current keyword avoids Pandoc');
is_deeply(\@events, ['hits'], 'current read reported as a hit');
$one->update({ abstract_render_version => 0 });
like(read_html($rs->find(1), 'abstract', \&pandoc), qr{<strong>First</strong>}, 'stale abstract repaired');

my $two = $rs->find(2);
$two->update({abstract => '<b>raw</b>'});
is(display_html($two, 'abstract', sub { die "render failure\n" }, $report),
   '&lt;b&gt;raw&lt;/b&gt;', 'missing HTML falls back to escaped source');
ok(!defined $rs->find(2)->abstract_html, 'fallback not cached');

sub backfill {
    open my $fh, '-|', $^X, "$root/bin/article-html.pl", '--keywords', $file or die $!;
    my $output = do { local $/; <$fh> };
    close $fh or die "Batch failed: $?";
    return $output;
}
like(backfill(), qr/rendered=1 skipped=1 failed=0/, 'keyword-only backfill');
like(backfill(), qr/rendered=0 skipped=2 failed=0/, 'keyword backfill idempotent');

$two = $rs->find(2);
$two->update({abstract => '', %{rendered_fields('abstract', '', sub { die 'unexpected render' })}});
is($rs->find(2)->abstract_html, '', 'clearing abstract clears derived HTML');
ok(is_current($rs->find(2), 'abstract'), 'empty abstract cached');
done_testing;
