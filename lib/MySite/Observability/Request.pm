package MySite::Observability::Request;

use strict;
use warnings;
use Moo;
use Time::HiRes qw(clock_gettime CLOCK_MONOTONIC);

has request_id => (is => 'ro', required => 1);
has clock_us => (is => 'ro', default => sub {
    return sub { int(clock_gettime(CLOCK_MONOTONIC) * 1_000_000) };
});
has _stack => (is => 'ro', default => sub { [] });
has _us => (is => 'ro', default => sub {
    return { map { $_ => 0 } qw(database template markdown other) };
});

sub BUILD {
    my ($self) = @_;
    $self->start('other');  # root covers the entire HTTP request
}

sub start {
    my ($self, $name) = @_;
    my $at = $self->clock_us->();
    push @{$self->_stack}, { name => $name, at => $at, children => 0 };
}

sub stop {
    my ($self, $name) = @_;
    my $end = $self->clock_us->();
    my $stack = $self->_stack;
    my $frame = $stack->[-1];
    unless ($frame && $frame->{name} eq $name) {
        $self->{invalid} = 1;
        return;
    }

    pop @$stack;
    my $elapsed = $end - $frame->{at};
    my $own = $elapsed - $frame->{children};
    $stack->[-1]{children} += $elapsed if @$stack;
    $self->_us->{$name} += $own;
    $self->{counts}{$name}++;
    return { duration_ms => $elapsed / 1000, duration_self_ms => $own / 1000 };
}

sub finish {
    my ($self) = @_;
    my $stack = $self->_stack;
    return unless @$stack;
    # A missing end hook must not turn a partial trace into a valid sample.
    if (@$stack > 1 || $self->{invalid}) {
        return { duration_ms => ($self->clock_us->() - $stack->[0]{at}) / 1000,
                 timing_valid => 0 };
    }
    my $root = $self->stop('other');
    return {
        duration_ms => $root->{duration_ms},
        timing_valid => 1,
        component_us => $self->_us,
        counts => $self->{counts},
    };
}

1;
