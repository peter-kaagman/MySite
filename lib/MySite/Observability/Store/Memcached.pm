package MySite::Observability::Store::Memcached;

use Moo;
use Cache::Memcached;

has server => (
    is       => 'ro',
    required => 1,
);
has namespace_metrics => (
    is       => 'ro',
    required => 1,
);


has client => (
    is      => 'lazy',
    builder => '_build_client',
    init_arg => undef,
);

sub _build_client {
    my ($self) = @_;
    # print "Building Memcached client for server: ", $self->server, " with namespace: ", $self->namespace_metrics, "\n";
    return Cache::Memcached->new(
        servers         => [ $self->server ],
        namespace       =>  $self->namespace_metrics,
    );
}

sub get {
    my ($self, $key) = @_;
    # print "Getting key: $key from Memcached\n";

    return $self->client->get($key);
}

sub set {
    my ($self, $key, $value) = @_;

    return $self->client->set($key, $value);
}


sub inc {
    my ($self, $key, $amount) = @_;
    $amount //= 1;

    my $client = $self->client;
    my $result = $client->incr($key, $amount);
    return $result if defined $result;

    # Only one worker can initialize a missing key. If another worker
    # won the race, apply our delta to its value instead of overwriting it.
    return $amount if $client->add($key, $amount);
    return $client->incr($key, $amount);
}

1;
