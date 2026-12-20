package MySite::Schema::Debug::Metrics;

use Moo;
extends 'DBIx::Class::Storage::Statistics';

use Time::HiRes qw(gettimeofday tv_interval);

has obs => (
    is       => 'ro',
    required => 1,
);

has timing_provider => (is => 'ro');

sub query_start {
    my ($self, $sql, @bind) = @_;

    # DBIC also runs outside Dancer requests.
    my $timing = eval { $self->timing_provider && $self->timing_provider->() };
    $timing->start('database') if $timing;
    $self->{_query} = [$timing, [gettimeofday]];

    return;
}

sub query_end {
    my ($self, $sql, @bind) = @_;

    my $query = delete $self->{_query} or return;
    my ($timing, $start) = @$query;
    my $sample = $timing && $timing->stop('database');
    my $duration_ms = $sample ? $sample->{duration_ms} : tv_interval($start) * 1000;

    $self->obs->event(
        domain      => 'database',
        request_id  => $timing ? $timing->request_id : undef,
        action      => 'query',
        duration_ms => $duration_ms,
    );

    return;
}

1;
