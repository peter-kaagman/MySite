package MySite::ImageAsset;

use Moo;
use JSON;
use File::Spec;
use utf8;

# Attributen voor een afbeelding en zijn varianten/metadata
has src     => (is => 'ro', required => 1);
has alt     => (is => 'ro', default => sub { '' });
has caption => (is => 'ro', default => sub { '' });
has types   => (is => 'ro', default => sub { [] }); # bijv. ['webp','jpg']
has sizes   => (is => 'ro', default => sub { [] }); # bijv. ['800w','400w']
has meta    => (is => 'ro', default => sub { {} }); # extra metadata uit JSON

# Constructor vanuit JSON-metadata (optioneel)
sub from_metadata {
    my ($class, $src, $meta) = @_;
    return $class->new(
        src     => $src,
        alt     => $meta->{alt} // '',
        caption => $meta->{caption} // '',
        types   => $meta->{types} // [],
        sizes   => $meta->{sizes} // [],
        meta    => $meta,
    );
}

# Genereer de volledige <figure> structuur
sub as_figure_html {
    my ($self) = @_;
    my $src = $self->src;
    my $alt = $self->alt;
    my $caption = $self->caption;
    my $figcaption = $caption ? qq{<figcaption>$caption</figcaption>} : '';
    # Voorbeeld: voeg een <picture> toe met webp/jpg als types aanwezig zijn
    my $picture = "<picture>";
    foreach my $type (@{$self->types}) {
        my $type_ext = $type eq 'webp' ? 'image/webp' : "image/$type";
        (my $type_src = $src) =~ s/\.[^.]+$/.$type/;
        $picture .= qq{<source type=\"$type_ext\" srcset=\"$type_src\">};
    }
    $picture .= qq{<img src=\"$src\" alt=\"$alt\">};
    $picture .= "</picture>";
    return qq{<figure>$picture$figcaption</figure>};
}

# BUILD-methode voor metadata
sub BUILD {
    my $self = shift;
    my $meta_file = File::Spec->catfile('public', 'images', 'meta.json');
    return unless -e $meta_file;
    open my $fh, '<:utf8', $meta_file or return;
    my $json = do { local $/; <$fh> };
    close $fh;
    my $all_meta = eval { decode_json($json) } || {};
    my $src_key = $self->src;
    if (my $meta = $all_meta->{ $src_key }) {
        $self->{caption} = $meta->{caption} if $meta->{caption};
        $self->{alt}     = $meta->{alt}     if $meta->{alt};
        $self->{types}   = $meta->{types}   if $meta->{types};
        $self->{sizes}   = $meta->{sizes}   if $meta->{sizes};
        $self->{meta}    = $meta;
    }
}

1;