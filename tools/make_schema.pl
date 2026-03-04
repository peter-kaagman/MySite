#!/usr/bin/env perl

use strict;
use warnings;
use FindBin;
use lib "$FindBin::Bin/../local/lib/perl5";
use DBIx::Class::Schema::Loader qw/make_schema_at/;

# Zet pad naar project root en database
my $project_root = "$FindBin::Bin/..";
my $db_file = "$project_root/db/mysite.sqlite";
my $schema_dir = "$project_root/lib";

# Voer schema sync uit
make_schema_at(
    'MySite::Schema',
    { debug => 1, dump_directory => $schema_dir },
    [ "dbi:SQLite:dbname=$db_file", '', '' ]
);

print "Schema gegenereerd in $schema_dir\n";
