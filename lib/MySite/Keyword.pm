package MySite::Keyword;

use v5.11;
use utf8;
use Dancer2 appname => 'MySite', with => {};
use Dancer2::Plugin::DBIC;
use Crypt::URandom qw(urandom);
use MySite::ErrorHandler qw(db_guard template_error);
use MySite::RenderedContent qw(rendered_fields);
use MySite::Utils qw(user_can_edit);

# A keyword is shared across articles. Article ownership alone is not enough
# to edit its public description.
sub _can_edit_keyword {
  return user_can_edit($_[0], undef, [qw(Admin Editor)]);
}

sub _keyword_overview {
  my $slug = route_parameters->get('slug');
  my $keyword = schema->resultset('Keyword')->find({ slug => $slug });
  unless ($keyword) {
    return template_error(
      title  => 'Keyword niet gevonden',
      error  => 'Dit keyword bestaat niet.',
      status => 404
    );
  }

  my @articles = $keyword->articles->search(
    { deleted_at => undef },
    { order_by => { '-desc' => 'created' } }
  )->all;

  my $abstract_html = MySite::Utils::stored_html($keyword, 'abstract');
  my $edit_token;
  if (_can_edit_keyword(session->read('user'))) {
    $edit_token = session->read('keyword_abstract_csrf');
    unless ($edit_token) {
      $edit_token = unpack('H*', urandom(32));
      session->write('keyword_abstract_csrf', $edit_token);
    }
  }

  my $breadcrumbs = [
    { name => 'Home', url => '/' },
    { name => $keyword->title, url => $keyword->url },
  ];

  template 'article/list' => {
    abstracts => MySite::Utils::article_abstracts(@articles),
    title => 'MySite artikelen voor het keyword: ' . $keyword->title,
    meta_description => 'Welkom op MySite, een lijst van artikelen met het keyword: ' . $keyword->title,
    list_header => $keyword->title,
    keyword => $keyword,
    keyword_abstract_html => $abstract_html,
    keyword_edit_token => $edit_token,
    list => \@articles,
    page_type => 'article_list',
    itemtype => 'TechArticle',
    breadcrumbs => $breadcrumbs,
    authors => MySite::Utils::graph_people(@articles),
    datetime_to_human => \&MySite::Utils::datetime_to_human,
  };
}

sub _update_abstract {
  my $user = session->read('user');
  return template_error(title => 'Niet ingelogd', error => 'Log in om een keyword te bewerken.', status => 401)
    unless $user;
  return template_error(title => 'Geen toegang', error => 'Je mag dit keyword niet bewerken.', status => 403)
    unless _can_edit_keyword($user);

  my $expected = session->read('keyword_abstract_csrf');
  my $submitted = body_parameters->get('csrf_token');
  return template_error(title => 'Ongeldige aanvraag', error => 'Open het keyword opnieuw en probeer het nog eens.', status => 403)
    unless defined($expected) && length($expected)
      && defined($submitted) && $submitted eq $expected;

  my $source = body_parameters->get('abstract');
  return template_error(title => 'Ongeldige aanvraag', error => 'Abstract ontbreekt.', status => 400)
    unless defined $source && !ref $source;

  my $keyword = schema->resultset('Keyword')->find({ slug => route_parameters->get('slug') });
  return template_error(title => 'Keyword niet gevonden', error => 'Dit keyword bestaat niet.', status => 404)
    unless $keyword;

  # Pandoc runs before the database write. Store source and derived fields
  # together so a failed render never replaces the previous abstract.
  my ($ok) = db_guard(
    action => 'save keyword abstract',
    user => $user,
    code => sub {
      my $fields = rendered_fields('abstract', $source, \&MySite::Utils::render_stored_markdown);
      $keyword->update({ abstract => $source, %$fields });
      return 1;
    },
  );
  return template_error(title => 'Opslaan mislukt', error => 'De abstract is niet opgeslagen.', status => 500)
    unless $ok;

  return redirect $keyword->url, 303;
}

1;
