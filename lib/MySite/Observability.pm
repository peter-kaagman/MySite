package MySite::Observability;

use Moo;
use JSON qw(encode_json);
use Time::HiRes qw(time);
use IO::Handle;
use Data::Dumper;

STDOUT->autoflush(1);

has histograms => (
    is => 'ro',
    default => sub {
        {
            mysite_http_request_duration_ms => [
                10, 20, 50, 100, 200, 500, 1000, 2000,
            ],

            mysite_db_query_duration_ms => [
                1, 2, 5, 10, 50, 100,
            ],

            mysite_markdown_render_duration_ms => [
                10, 20, 50, 100, 200, 500, 1000, 2000,
            ],

            mysite_template_render_duration_ms => [
                10, 20, 50, 100, 200, 500, 1000, 2000,
            ],
            mysite_template_render_self_duration_ms => [
                10, 20, 50, 100, 200, 500, 1000, 2000,
            ],

            mysite_healthcheck_duration_ms => [
                0.1, 0.5, 1, 2, 5, 10, 50, 100, 500
            ],
            mysite_metrics_scrape_duration_ms => [
                5, 10, 20, 50, 100, 200, 500
            ],
        };
    },
);

has store => (
    is       => 'ro',
    required => 1,
);

has loki_enabled => (
    is      => 'ro',
    default => sub { 0 },
);

my %html_counters = map { $_ => "mysite_html_${_}_total" }
    qw(hits missing stale render_errors);

sub event {
    my ($self, %event) = @_;
    # print "Observability event: ", Dumper(\%event), "\n";
    my $domain = $event{domain} // '';

    if ($domain eq 'http') {
        $self->_handle_http_event(%event);
        $self->_emit_loki(%event) if $self->loki_enabled;
    }
    elsif ($domain eq 'database') {
        $self->_handle_database_event(%event);
    }
    elsif ($domain eq 'crawler') {
        $self->_handle_crawler_event(%event);
    }
    elsif ($domain eq 'article_html') {
        my $counter = $html_counters{$event{action} // ''};
        $self->_inc_counter($counter) if defined $counter;
    }
    elsif ($domain eq 'markdown') {
        $self->_handle_markdown_event(%event);
    } 
    elsif ($domain eq 'template') {
        $self->_handle_template_event(%event);
    } 
    elsif ($domain eq 'health') {
        $self->_record_duration('mysite_healthcheck_duration_ms', $event{duration_ms})
            if ($event{action} // '') eq 'request';
    }
    elsif ($domain eq 'metrics') {
        $self->_handle_metrics_event(%event);
    }
    else {
        $self->_emit_loki(%event) if $self->loki_enabled;
    }

    return;
}

# Each timed event contributes to exactly one bin. Untimed events
# contribute only to the corresponding event total.
my %event_total = (
    mysite_http_request_duration_ms => 'mysite_http_requests_total',
    mysite_db_query_duration_ms => 'mysite_db_queries_total',
    mysite_markdown_render_duration_ms => 'mysite_markdown_render_total',
    mysite_template_render_duration_ms => 'mysite_template_render_total',
    mysite_healthcheck_duration_ms => 'mysite_healthchecks_total',
    mysite_metrics_scrape_duration_ms => 'mysite_metrics_scrapes_total',
);

my @components = qw(database template markdown other);

sub prometheus_export {
    my ($self) = @_;
    my @out = (
        '# TYPE mysite_crawler_requests_total counter',
        'mysite_crawler_requests_total '
            . ($self->store->get('mysite_crawler_requests_total') // 0),
    );

    for my $metric (sort values %html_counters) {
        push @out, "# TYPE $metric counter",
            "$metric " . ($self->store->get($metric) // 0);
    }

    push @out, '# TYPE mysite_request_component_seconds_total counter';
    for my $name (@components) {
        my $us = $self->store->get("breakdown:${name}:us") // 0;
        push @out, qq{mysite_request_component_seconds_total{component="$name"} }
            . ($us / 1_000_000);
    }
    for my $result (qw(valid invalid)) {
        my $metric = "mysite_request_breakdown_${result}_total";
        push @out, "# TYPE $metric counter",
            "$metric " . ($self->store->get("breakdown:$result") // 0);
    }

    for my $name (sort keys %{ $self->histograms }) {
        my $count = 0;
        push @out, "# TYPE $name histogram";
        for my $limit (@{ $self->_buckets_for_histogram($name) }, '+Inf') {
            $count += $self->store->get("v2:${name}:bin:$limit") // 0;
            push @out, qq{${name}_bucket{le="$limit"} $count};
        }

        my $us = $self->store->get("v2:${name}:sum_us") // 0;
        push @out, "${name}_sum " . ($us / 1000), "${name}_count $count";

        if (my $total = $event_total{$name}) {
            my $untimed = $self->store->get("v2:${name}:untimed") // 0;
            push @out, "# TYPE $total counter", "$total " . ($count + $untimed);
        }
    }

    return join("\n", @out) . "\n";
}

sub _emit_loki {
    my ($self, %event) = @_;

    print STDOUT encode_json({
        source  => 'observe',
        version => 1,
        ts      => int(time() * 1000),
        %event,
    }) . "\n";

    return;
}

sub _handle_http_event {
    my ($self, %event) = @_;
    # print "Handling HTTP event: ", Dumper(\%event), "\n";

    return unless ($event{action} // '') eq 'request';

    $self->_record_duration('mysite_http_request_duration_ms', $event{duration_ms});

    # Only complete HTTP traces contribute to the component denominator.
    return unless exists $event{timing_valid};
    unless ($event{timing_valid}) {
        $self->store->inc('breakdown:invalid');
        return;
    }
    for my $name (@components) {
        my $us = $event{component_us}{$name};
        $self->store->inc("breakdown:${name}:us", $us) if $us;
    }
    $self->store->inc('breakdown:valid');

    return;
}

sub _handle_database_event {
    my ($self, %event) = @_;

    return unless ($event{action} // '') eq 'query';

    $self->_record_duration('mysite_db_query_duration_ms', $event{duration_ms});

    return;
}

sub _handle_crawler_event {
    my ($self, %event) = @_;

    return unless ($event{action} // '') eq 'visit';

    $self->_inc_counter(
        'mysite_crawler_requests_total'
    );

    return;
}

sub _handle_markdown_event {
    my ($self, %event) = @_;

    return unless ($event{action} // '') eq 'render';

    $self->_record_duration('mysite_markdown_render_duration_ms', $event{duration_ms});

    return;
}

sub _handle_template_event {
    my ($self, %event) = @_;

    return unless ($event{action} // '') eq 'render';

    $self->_record_duration('mysite_template_render_duration_ms', $event{duration_ms});
    
    if (defined $event{duration_self_ms}) {
        # print "Observing template render self duration: $event{duration_self_ms} ms\n";
        $self->_observe_histogram(
            'mysite_template_render_self_duration_ms',
            $event{duration_self_ms}
        );
    }

    return;
}

sub _inc_counter {
    my ($self, $name) = @_;
    # print "Incrementing counter: $name\n";

    $self->store->inc($name);

    return;
}

sub _record_duration {
    my ($self, $name, $value) = @_;

    unless (defined $value) {
        return $self->store->inc("v2:${name}:untimed");
    }
    return $self->_observe_histogram($name, $value);
}

sub _observe_histogram {
    my ($self, $name, $value) = @_;

    # Use disjoint bins and integer microseconds for atomic increments.
    # A clock adjustment must never produce a negative Memcached delta.
    $value = 0 if $value < 0;
    my $bin = '+Inf';
    for my $limit (@{ $self->_buckets_for_histogram($name) }) {
        if ($value <= $limit) {
            $bin = $limit;
            last;
        }
    }

    return unless defined $self->store->inc("v2:${name}:bin:$bin");
    my $us = int($value * 1000 + 0.5);
    $self->store->inc("v2:${name}:sum_us", $us) if $us;
    return;
}

sub _buckets_for_histogram {
    my ($self, $name) = @_;

    my $buckets = $self->histograms->{$name};

    die "Unknown histogram: $name"
        unless $buckets;

    return $buckets;
}

sub _handle_metrics_event {
    my ($self, %event) = @_;

    return unless ($event{action} // '') eq 'scrape';

    $self->_record_duration('mysite_metrics_scrape_duration_ms', $event{duration_ms});

    return;
}

1;
