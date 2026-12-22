use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use FindBin;
use MySite::Schema;
use MySite::ArticleHTML qw(pandoc rendered_fields read_html is_current);

my $root = "$FindBin::Bin/..";
my $file = tempdir(CLEANUP => 1) . '/legacy.sqlite';
my $schema = MySite::Schema->connect("dbi:SQLite:dbname=$file", '', '',
    { sqlite_unicode => 1, RaiseError => 1 });
my $db = $schema->storage->dbh;
$db->do('CREATE TABLE article (article_id INTEGER PRIMARY KEY, abstract TEXT, meta_description TEXT)');
$db->do('CREATE TABLE article_content (article_content_id INTEGER PRIMARY KEY, articleid INTEGER, version INTEGER, content TEXT)');
$db->do(q{INSERT INTO article VALUES (1, '', 'SEO')});
$db->do(q{INSERT INTO article_content VALUES (1,1,1,'**First**'), (2,1,2,'Second')});

sub batch {
    open my $fh, '-|', $^X, "$root/bin/article-html.pl", '--migrate', $file or die $!;
    my $output = do { local $/; <$fh> };
    close $fh or die "Batch failed: $?";
    return $output;
}

like(batch(), qr/rendered=3 skipped=0 failed=0/, 'upgrade and backfill');
like(batch(), qr/rendered=0 skipped=3 failed=0/, 'idempotent');
is($db->selectrow_array('SELECT abstract_html FROM article'), '', 'empty abstract cached');
is($db->selectrow_array('SELECT meta_description FROM article'), 'SEO', 'SEO untouched');
my $rs = $schema->resultset('ArticleContent')->search({}, {
    columns => [qw(article_content_id articleid version content body_html render_version)]
});
my $first = $rs->find(1);
like(read_html($first, 'content', sub { die 'unexpected render' }),
    qr/<strong>First<\/strong>/, 'selected version uses stored HTML');
is($rs->find(2)->version, 2, 'editorial version intact');
$first->update({ render_version => 0 });
eval { read_html($first, 'content', sub { die "render failure\n" }) };
like($@, qr/render failure/, 'render failure propagated');
ok(!is_current($rs->find(1), 'content'), 'no failed result cached');
like(read_html($first, 'content', \&pandoc), qr/First/, 'stale version repaired');
$first = $rs->find(1);
$first->update({body_html => undef});
eval {
    read_html($first, 'content', sub {
        $db->do(q{UPDATE article_content SET content='edited' WHERE article_content_id=1});
        return 'stale';
    });
};
like($@, qr/Source changed/, 'concurrent edit detected');
ok(!defined $rs->find(1)->body_html, 'stale HTML not written');
like(batch(), qr/rendered=1 skipped=2 failed=0/, 'repair missing only');
like(pandoc("~~~mermaid\nA --> B\n~~~"), qr/<pre class="mermaid">A --(?:>|&gt;) B/, 'Mermaid wrapper');
done_testing;
