package MySite::Utils;

use v5.11;
use utf8;
use Dancer2 appname => 'MySite', with => {};
use Dancer2::Plugin::DBIC;

use MySite::ArticleHTML qw(pandoc read_html);
use Exporter 'import';
# # use parent 'Exporter::Tiny';
use Time::HiRes qw(gettimeofday tv_interval);

our @EXPORT_OK = qw(render_markdown user_can_edit slugify unique_slug  datetime_to_machine datetime_to_human graph_people);
# our %EXPORT_TAGS = (
#   all => \@EXPORT_OK,
# );

# Use a Markdown rendering library to convert Markdown to HTML
sub render_markdown {
  my ($markdown) = @_;
  return '' unless defined $markdown && length $markdown;
  my $timing = var('timing');
  my $start = [gettimeofday];
  $timing->start('markdown') if $timing;
  my $html = eval { pandoc($markdown) };
  my $error = $@;
  my $sample = $timing && $timing->stop('markdown');
  die $error if length $error;

  $MySite::obs->event(
    domain => 'markdown', action => 'render', request_id => var('request_id'),
    duration_ms => $sample ? $sample->{duration_ms} : tv_interval($start) * 1000,
  );
  return $html;
}

sub article_html {
  my ($row, $field) = @_;
  my $html = eval { read_html($row, $field, \&render_markdown) };
  return $html unless $@;
  error "HTML repair failed for $field id=" . $row->id . ": $@";
  require HTML::Entities;
  return HTML::Entities::encode_entities($row->get_column($field));
}

# Slug helper: normalize text to URL-safe slug
sub slugify {
  my ($text) = @_;
  $text //= '';
  $text = lc $text;
  $text =~ s/[^a-z0-9]+/_/g;
  $text =~ s/^_+|_+$//g;
  $text = 'artikel' unless length $text;
  return $text;
}

# Generate a unique slug based on base text
sub unique_slug {
  my ($base_text) = @_;
  my $base = slugify($base_text);
  my $slug = $base;
  my $counter = 2;

  while (schema->resultset('Article')->find({ slug => $slug, deleted_at => undef })) {
    $slug = $base . '_' . $counter;
    $counter++;
  }

  return $slug;
}

# # Auth helper: return user hashref if logged in, else 401 response
# sub require_user_logged_in {
#   # Deprecated: use session->read('user') directly in routes
#   error "require_user_logged_in called (deprecated)";
#   return 0; # failure by default
# }

# Auth helper: check if user can edit given article (owner/Admin/Editor)
sub user_can_edit {
  my ($user, $author, $allowed_roles) = @_;
  my $result = 0;
  
  # For new articles (no author yet), check role only
  if (!$author) {
    if ($user && grep { $_ eq $user->{role} } @$allowed_roles) {
      debug "Authorization check passed: role ", $user->{role}, " allowed for new article";
      $result = 1;
    }
  } elsif ($user && $author) {
    # For existing articles, check role or ownership
    my $author_name = $author->username();
    if (grep { $_ eq $user->{role} } @$allowed_roles) {
      debug "Authorization check passed: role ", $user->{role}, " allowed for article";
      $result = 1;
    } elsif ($user->{username} && $user->{username} eq $author_name && grep { $_ eq 'Owner' } @$allowed_roles) {
      debug "Authorization check passed: user ", $user->{username}, " is owner";
      $result = 1;
    }
  }
  return $result;
}



sub datetime_to_machine {
  my ($dt) = @_;
  die unless (ref($dt) && $dt->isa('DateTime'));
  return $dt->rfc3339; 
}

sub datetime_to_human {
  my ($dt) = @_;
  die unless (ref($dt) && $dt->isa('DateTime'));
  return $dt->strftime('%d-%m-%Y');
}

sub graph_people {
    my @articles = @_;
    my %people;
    for my $article (@articles) {
        # debug "Processing article ", $article->id, " for author ", $article->authorid->username;
        my $author = $article->authorid or next;
        $people{$author->id} = $author;
    }

    if (my $publisher = schema->resultset('User')->find({
        username => 'peter-kaagman'
    })) {
        $people{$publisher->id} = $publisher;
    }

    return [values %people];
}
42;
