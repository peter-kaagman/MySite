package MySite::Hooks;

use Dancer2 appname => 'MySite';
use Dancer2::Plugin::DBIC;
use Time::HiRes;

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

  # metrics
  var template_request_start_time => Time::HiRes::time();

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

    my $end_time   = Time::HiRes::time();
    my $start_time = var('template_request_start_time');
    my $duration_ms = ($end_time - $start_time) * 1000;
    my $markdown_ms = var('markdown_render_total') // 0;
    my $duration_self_ms = $duration_ms - $markdown_ms;
    $duration_self_ms = 0 if $duration_self_ms < 0;

    # debug "Template render duration: $duration_ms ms (self: $duration_self_ms ms, markdown: $markdown_ms ms)";

    $MySite::obs->event(
        domain           => 'template',
        action           => 'render',
        request_id       => var('request_id'),
        duration_ms      => $duration_ms,
        duration_self_ms => $duration_self_ms,
    );
};

hook before => sub {
  # debug "Request started: ", request->method, " ", request->path;
  var request_start_time => Time::HiRes::time();
  # debug "Assigned request_start_time: ", var('request_start_time');
  var request_id => $uuid_gen->create_str();
  # debug "Assigned request_id: ", var('request_id');
  var markdown_render_total => 0;

};

hook after => sub {
  my $response = shift;
  my $request_start_time = var('request_start_time');
  my $request_end_time = Time::HiRes::time();
  my $duration = $request_end_time - $request_start_time;
  # debug "Request ended: ", request->method, " ", request->path, " (", $response->status, ") in ", sprintf("%.3f", $duration), " seconds";

  # Metric
  if (request->path =~ m{^/metrics(?:/|$)}) {
    $MySite::obs->event(
      domain      => 'metrics',
      action      => 'scrape',
      request_id  => var('request_id'),
      duration_ms => int($duration * 1000),
    );
  }else{
    $MySite::obs->event(
      domain      => 'http',
      action      => 'request',
      request_id  => var('request_id'),
      duration_ms => int($duration * 1000),
    );
  }

  # Log event for Loki
  $MySite::obs->event(
    domain      => 'http_request',
    action      => 'request',
    request_id  => var('request_id'),
    path        => request->path,
    method      => request->method,
    status      => $response->status,
    user_agent  => request->user_agent,
    remote_ip   => request->address,
  );

};

1;