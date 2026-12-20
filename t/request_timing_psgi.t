use strict;
use warnings;
use MySite;
use Test::More;
use Plack::Test;
use HTTP::Request::Common;

{
    package Local::TimingStore;
    sub get { $_[0]->{$_[1]} }
    sub inc { $_[0]->{$_[1]} += $_[2] // 1 }
}

# Keep the real observer shared by the hooks and DBIC, isolate its counters.
my $store = bless {}, 'Local::TimingStore';
my $test = Plack::Test->create(MySite->to_app);
{
    no warnings 'redefine';
    local *MySite::Observability::store = sub { $store };
    ok $test->request(GET '/health')->is_success, 'health';
    is $store->{'breakdown:valid'}, 1, 'health included as normal HTTP';
    ok $test->request(GET '/article/list')->is_success, 'article list';
    is $store->{'breakdown:valid'}, 2, 'template request complete';
    ok $store->{'breakdown:database:us'}, 'DBIC found active request';
    ok $store->{'breakdown:template:us'}, 'template hook recorded';
    my $total = 0;
    $total += $store->{"breakdown:${_}:us"} // 0 for qw(database template markdown other);
    is $total, $store->{'v2:mysite_http_request_duration_ms:sum_us'}, 'all HTTP time accounted for';
    ok $test->request(GET '/metrics')->is_success, 'metrics available';
    is $store->{'breakdown:valid'}, 2, 'scrape excluded';
}
done_testing;
