package MySite::Hooks;

use Dancer2 appname => 'MySite';
use Dancer2::Plugin::DBIC;
use MySite::Observability::Request;

use Data::UUID;

my $uuid_gen = Data::UUID->new();

# Hooks
hook before_template_render => sub {
  my $tokens = shift;

  my $base_url = config->{base_url}
    ? config->{base_url}
    : request->base;
  $base_url =~ s{/$}{};
  $tokens->{base_url} = $base_url;

  # Add the current path to the tokens for canonical URL generation
  $tokens->{path} = request->path;

  # Add the user session to the tokens for template access
  $tokens->{user} = session->read('user');

  my $timing = var('timing');
  $timing->start('template') if $timing;

  # last 5 articles for sidebar
  my $articles = schema->resultset('Article')->search(
    { deleted_at => undef },
    { order_by => { '-desc' => ['created'] }, rows => 5 }
  );
  $tokens->{recent_articles} = [ 
    map { 
      { 
        title => $_->title, 
        url => $_->url 
      } 
    } $articles->all 
  ];

  # Categories for sidebar with article count
    my $categories = schema->resultset('Category')->search(
        {},
        { order_by => { '-desc' => ['created'] } }
    );
    $tokens->{categories} = [
        map {
            my $category = $_;
            my $article_count = schema->resultset('Article')->search(
                { categoryid => $category->id, deleted_at => undef }
            )->count;
            if ($article_count > 0) {
                {
                    title => $category->title,
                    url => $category->url,
                    article_count => $article_count,
                }
            } else {
                ();
            }
        } $categories->all
    ];

  # Top 5 keywords for sidebar based on article count
  my $keywords_rs = schema->resultset('Keyword')->search(
    {
      'articleid.deleted_at' => undef,
    },
    {
      join => { article_keywords => 'articleid' },
      columns => [qw/keyword_id title slug/],
      '+select' => [ { count => { distinct => 'article_keywords.articleid' } } ],
      '+as' => ['article_count'],
      group_by => [qw/me.keyword_id me.title me.slug/],
      order_by => { -desc => \[ 'COUNT(DISTINCT article_keywords.articleid)' ] },
      rows => 5,
    }
  );
  $tokens->{top_keywords} = [
    map {
      {
        name => $_->title,
        url => $_->url,
        article_count => $_->get_column('article_count') + 0,
      }
    } $keywords_rs->all
  ];

};

hook after_template_render => sub {
  my $timing = var('timing') or return;
  my $sample = $timing->stop('template') or return;
  $MySite::obs->event(
    domain => 'template', action => 'render',
    request_id => $timing->request_id, %$sample,
  );
};

hook before => sub {
  my $id = $uuid_gen->create_str();
  var request_id => $id;
  var timing => MySite::Observability::Request->new(request_id => $id);
};

hook after => sub {
  my $response = shift;
  my $timing = var('timing') or return;
  my $summary = $timing->finish or return;
  var timing => undef;

  my $path = request->path;
  my $domain = $path =~ m{^/metrics(?:/|$)} ? 'metrics'
             : $path =~ m{^/health/?$}      ? 'health'
             : 'http';
  $MySite::obs->event(
    domain => $domain,
    action => $domain eq 'metrics' ? 'scrape' : 'request',
    request_id => $timing->request_id,
    %$summary,
  );

  my %fields = (
    duration_ms => $summary->{duration_ms},
    timing_valid => $summary->{timing_valid},
  );
  if ($domain eq 'http' && $summary->{timing_valid}) {
    for my $name (qw(database template markdown other)) {
      my $key = $name eq 'database' ? 'db' : $name;
      $fields{"${key}_ms"} = $summary->{component_us}{$name} / 1000;
      $fields{"${key}_count"} = $summary->{counts}{$name} // 0
        unless $name eq 'other';
    }
  }

  $MySite::obs->event(
    %fields,
    domain      => 'http_request',
    action      => 'request',
    request_id  => var('request_id'),
    path        => $path,
    method      => request->method,
    status      => $response->status,
    user_agent  => request->user_agent,
    remote_ip   => request->address,
  );

};

1;
