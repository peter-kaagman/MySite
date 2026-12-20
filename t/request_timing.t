use strict;
use warnings;
use Test::More;
use MySite::Observability::Request;
use MySite::Observability;
use MySite::Schema::Debug::Metrics;

{
    package Local::Store;
    sub get { $_[0]->{$_[1]} }
    sub inc { $_[0]->{$_[1]} += $_[2] // 1 }
}

my $now = 0;
sub timer {
    MySite::Observability::Request->new(request_id => shift, clock_us => sub { $now });
}
my $obs = MySite::Observability->new(store => bless({}, 'Local::Store'));
my $t = timer('article');
my $other = timer('health');
my $db = MySite::Schema::Debug::Metrics->new(
    obs => $obs, timing_provider => sub { $t },
);

$now = 3;
$db->query_start('select 1');
$now = 8;
$db->query_end('select 1');
$now = 10;
$t->start('template');
$now = 12;
$db->query_start('select 2');
$now = 17;
$db->query_end('select 2');
$now = 20;
$t->start('markdown');
$now = 45;
$t->stop('markdown');
$now = 55;
is_deeply $t->stop('template'), { duration_ms => 0.045, duration_self_ms => 0.015 },
    'template excludes SQL and markdown';
$now = 60;
my $result = $t->finish;
is_deeply $result->{component_us}, { database => 10, markdown => 25, template => 15, other => 10 },
    'each microsecond assigned once';
is $result->{duration_ms}, 0.06, 'sub-millisecond HTTP duration';
is $result->{counts}{database}, 2, 'two DBIC callbacks';
is $other->finish->{component_us}{other}, 60, 'independent health request';

$obs->event(domain => 'http', action => 'request', %$result);
$obs->event(domain => 'metrics', action => 'scrape', %$result);
$obs->event(domain => 'health', action => 'request', %$result);
my $bad = timer('broken');
$bad->start('template');
$bad->stop('database');
$now++;
my $invalid = $bad->finish;
ok !$invalid->{timing_valid}, 'unclosed frame rejected';
$obs->event(domain => 'http', action => 'request', %$invalid);
my $out = $obs->prometheus_export;
like $out, qr/^mysite_healthchecks_total 1$/m, 'separate health counter';
like $out, qr/^mysite_healthcheck_duration_ms_sum 0\.06$/m, 'separate health timing';
like $out, qr/^mysite_http_requests_total 2$/m, 'health and scrape excluded from HTTP';
like $out, qr/^mysite_request_breakdown_valid_total 1$/m, 'health, scrapes and invalid traces excluded';
like $out, qr/^mysite_request_breakdown_invalid_total 1$/m, 'invalid trace counted';
like $out, qr/^mysite_http_request_duration_ms_count 2$/m, 'HTTP histogram retained';
my ($seconds) = $out =~ /^mysite_request_component_seconds_total\{component="database"\} (\S+)/m;
is 0 + $seconds, 0.00001, 'database exported in seconds';

$t = timer('list');
for (1..2) {
    $t->start('template');
    $now += 3;
    for (1..2) {
        $t->start('markdown');
        $now += 7;
        $t->stop('markdown');
    }
    is $t->stop('template')->{duration_self_ms}, 0.003, 'no carryover across renders';
}
$t->start('markdown');
$now++;
$t->stop('markdown');
is $t->finish->{component_us}{markdown}, 29, 'markdown inside and outside templates';

$t = undef;
$db->query_start('select 3');
$db->query_end('select 3');
like $obs->prometheus_export, qr/^mysite_db_query_duration_ms_count 3$/m, 'query outside request';
done_testing;
