package MySite::MdParser;

use v5.20;
use utf8;
use Mojo::Base -base;
use Exporter 'import';
our @EXPORT_OK = qw(render_markdown);

# Flow-functie: voert alle parsing/postprocessing stappen uit
sub render_markdown {
    my ($markdown) = @_;
    return '' unless defined $markdown && length $markdown;

    my $html = _pandoc_to_html($markdown);
    my $dom = Mojo::DOM->new($html);
    $dom = _postprocess_img_tags($dom);
    # Voeg hier eenvoudig meer helpers toe voor extra stappen, bijv:
    # $dom = _andere_helper($dom);
    return $dom->to_string // '';
}

# Helper: Markdown -> HTML via PanDoc
sub _pandoc_to_html {
    my ($markdown) = @_;
    require IPC::Open2;
    my $pid = IPC::Open2::open2(my $out, my $in, 'pandoc', '-f', 'markdown+link_attributes', '-t', 'html');
    binmode $in,  ':utf8';
    binmode $out, ':utf8';
    print $in $markdown;
    close $in;
    local $/ = undef;
    my $html = <$out>;
    close $out;
    waitpid($pid, 0);
    return $html;
}

# Helper: img-tag postprocessing (nu met Mojo::DOM)
sub _postprocess_img_tags {
    my ($dom) = @_;

    # Voorbeeld: voor elke <figure> met een <img>, vervang de hele <figure> door de HTML van een ImageAsset object
    $dom->find('figure')->each(sub {
        my $figure = $_;
        my $img = $figure->at('img');
        return unless $img;

        my $src = $img->attr('src') // '';
        return unless $src;

        # Simuleer ImageAsset object (stub)
        my $image_asset = ImageAsset->new(
            src => $src,
            alt => $img->attr('alt') // '',
            caption => $figure->at('figcaption') ? $figure->at('figcaption')->all_text : '',
        );
        # Vervang de hele <figure> door de HTML van het object
        $figure->replace($image_asset->as_figure_html);
    });

    return $dom;
}

# Stub voor ImageAsset object
{
    package ImageAsset;
    sub new {
        my ($class, %args) = @_;
        return bless { %args }, $class;
    }
    # Simpele HTML-generator (vervang later door echte logica)
    sub as_figure_html {
        my ($self) = @_;
        my $src = $self->{src} // '';
        my $alt = $self->{alt} // '';
        my $caption = $self->{caption} // '';
        my $figcaption = $caption ? qq{<figcaption>$caption</figcaption>} : '';
        return qq{<figure><img src="$src" alt="$alt">$figcaption</figure>};
    }
}

1;