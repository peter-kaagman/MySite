#!/usr/bin/env perl
use strict;
use warnings;
use FindBin;
use lib "$FindBin::Bin/../lib";
use MySite::Schema;
use MySite::ArticleHTML qw(pandoc read_html is_current);
use Getopt::Long qw(GetOptions);

my ($migrate, $article);
GetOptions('migrate' => \$migrate, 'article=i' => \$article) && @ARGV == 1 && -f $ARGV[0]
    or die "Usage: $0 [--migrate] [--article ID] existing.sqlite\n";
my $schema = MySite::Schema->connect("dbi:SQLite:dbname=$ARGV[0]", '', '',
    { sqlite_unicode => 1, RaiseError => 1 });
my @jobs = (
    [qw(Article article article_id abstract abstract_html abstract_render_version)],
    [qw(ArticleContent article_content articleid content body_html render_version)],
);
$schema->txn_do(sub {
    my $db = $schema->storage->dbh;
    for my $job (@jobs) {
        my (undef, $table, undef, undef, $html, $version) = @$job;
        my %exists = map { $_->{name} => 1 }
            @{$db->selectall_arrayref("PRAGMA table_info($table)", { Slice => {} })};
        die "Missing table $table\n" unless %exists;
        for my $col ($html, $version) {
            next if $exists{$col};
            die "Missing $table.$col (run with --migrate)\n" unless $migrate;
            my $type = $col eq $html ? 'TEXT' : 'INTEGER';
            $db->do("ALTER TABLE $table ADD COLUMN $col $type");
        }
    }
});

my ($done, $skip, $fail) = (0, 0, 0);
for my $job (@jobs) {
    my ($model, $table, $key, $field) = @$job;
    my $rs = $schema->resultset($model);
    $rs = $rs->search({$key => $article}) if defined $article;
    my ($pk) = $rs->result_source->primary_columns;
    # Finish the cursor before rendering or updating the same table.
    my @ids = $rs->get_column($pk)->all;
    $rs = $rs->search({}, { columns => [$pk, $field, $job->[4], $job->[5]] });
    for my $id (@ids) {
        my $row = $rs->find($id);
        next unless $row;
        if (is_current($row, $field)) { ++$skip; next }
        if (eval { read_html($row, $field, \&pandoc); 1 }) {
            print "$table id=$id rendered\n";
            ++$done;
        } else {
            warn "$table id=$id failed: $@";
            ++$fail;
        }
    }
}
print "rendered=$done skipped=$skip failed=$fail\n";
exit($fail ? 1 : 0);
