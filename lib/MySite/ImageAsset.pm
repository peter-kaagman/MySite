package MySite::ImageAsset;

use Moo;
use JSON;
use File::Spec;
use utf8;
use Dancer2 appname => 'MySite';

# =============================
# 1. Attributen
# =============================
has src     => (is => 'ro', default => sub { '' });
has upload  => (is => 'ro');
has conf    => (is => 'ro', default => sub { {} });
has base    => (is => 'ro'); # genormaliseerde basisnaam
has _suffix => (is => 'ro'); # formaat, bv. thumb, medium, large, of 'original'
has _ext    => (is => 'ro'); # extensie, bv. jpg, webp
has alt     => (is => 'ro', default => sub { '' });
has caption => (is => 'ro', default => sub { '' });
has types   => (is => 'ro', default => sub { [] }); # bijv. ['webp','jpg']
has sizes   => (is => 'ro', default => sub { [] }); # bijv. ['800w','400w']
has meta    => (is => 'ro', default => sub { {} }); # extra metadata uit JSON
has ok      => (is => 'rw', default => sub { 1 });
has response => (is => 'rw', default => sub { {} });

# =============================
# 2. BUILD/DEMOLISH
# =============================

sub BUILD {
    my $self = shift;

    return unless defined $self->src && length $self->src;

    # 1. Normaliseer base, suffix, ext op basis van src
    my ($base, $suffix, $ext) = MySite::ImageAsset::_normalize_src_parts($self->src);
    $self->{base}   = $base;
    $self->{_suffix} = defined $suffix && length $suffix ? $suffix : 'original';
    $self->{_ext}   = $ext // '';

    # 2. Metadata ophalen uit meta.json
    my $meta_file = File::Spec->catfile('public', 'images', 'meta.json');
    unless (-e $meta_file) {
        # meta.json ontbreekt: trigger rebuild via class method
        MySite::ImageAsset->_rebuild_meta_file();
    }
    if (-e $meta_file) {
        open my $fh, '<:utf8', $meta_file or return;
        my $json = do { local $/; <$fh> };
        close $fh;
        my $all_meta = eval { decode_json($json) } || {};
        if (my $meta = $all_meta->{ $self->{base} }) {
            $self->{caption} = $meta->{caption} if $meta->{caption};
            $self->{alt}     = $meta->{alt}     if $meta->{alt};
            $self->{types}   = $meta->{types}   if $meta->{types};
            $self->{sizes}   = $meta->{sizes}   if $meta->{sizes};
            $self->{meta}    = $meta;
        }
    }
}

sub prepare_upload {
    my $self = shift;

    my $upload = $self->upload;
    unless ($upload) {
        $self->ok(0);
        $self->response({ message => 'Geen bestand ontvangen.', status => 400 });
        return $self;
    }

    my $conf = $self->conf || {};
    my $max_size = $conf->{max_size} || 2 * 1024 * 1024;
    my $allowed_ext = $conf->{allowed_ext} || ['.jpg', '.jpeg', '.png', '.gif', '.webp'];
    my $allowed_mime = $conf->{allowed_mime} || ['image/jpeg', 'image/png', 'image/gif', 'image/webp'];

    my $filename = eval { $upload->filename } // '';
    my $size = eval { $upload->size } // 0;
    my $mime = eval { $upload->type } // '';
    my ($ext) = $filename =~ /(\.[^.]+)$/;

    unless ($ext && grep { lc($ext) eq lc($_) } @$allowed_ext) {
        $self->ok(0);
        $self->response({
            message => 'Ongeldig bestandstype. Alleen ' . join(', ', @$allowed_ext) . ' toegestaan.',
            status  => 400,
        });
        return $self;
    }

    unless (grep { lc($mime) eq lc($_) } @$allowed_mime) {
        $self->ok(0);
        $self->response({
            message => 'Ongeldig mime-type. Alleen ' . join(', ', @$allowed_mime) . ' toegestaan.',
            status  => 400,
        });
        return $self;
    }

    if ($size > $max_size) {
        $self->ok(0);
        $self->response({
            message => 'Bestand te groot (max ' . int($max_size / 1024 / 1024) . 'MB).',
            status  => 400,
        });
        return $self;
    }

    $self->ok(1);
    $self->response({});
    return $self;
}

# =============================
# 3. Helpers / Private Class methods
# =============================

sub _normalize_src_parts {
    my ($class, $src) = @_;
    my $config = config();
    my $img_cfg = $config->{image_upload} || {};
    my @suffixes = map { $_->{name} } @{ $img_cfg->{sizes} // [] };
    my @exts = map { s/^\.//r } @{ $img_cfg->{allowed_ext} // [] };
    my $suffix_re = @suffixes ? join('|', map { quotemeta } @suffixes) : '';
    my $ext_re = @exts ? join('|', map { quotemeta } @exts) : '';
    my $re = $suffix_re
        ? qr{^(.*?)(?:_($suffix_re))?(?:\.($ext_re))$}i
        : qr{^(.*?)(?:\.($ext_re))$}i;
    if ($src =~ $re) {
        my ($base, $suffix, $ext) = ($1, $2, $3);
        return ($base, $suffix, $ext);
    }
    $src =~ s/\.[^.]+$//;
    return ($src, undef, undef);
}

# =============================
# 6. Private class methods: meta.json rebuild
# =============================

sub _rebuild_meta_file {
    my ($class) = @_;
    my $img_dir = File::Spec->catdir('public', 'images');
    my $meta_file = File::Spec->catfile($img_dir, 'meta.json');
    my %meta;

    opendir(my $dh, $img_dir) or return;
    while (my $file = readdir($dh)) {
        next unless $file =~ /\.json$/i;
        my $json_path = File::Spec->catfile($img_dir, $file);
        open my $fh, '<:utf8', $json_path or next;
        my $json = do { local $/; <$fh> };
        close $fh;
        my $data = eval { decode_json($json) };
        next unless $data && $data->{base};
        $meta{ $data->{base} } = $data;
    }
    closedir($dh);

    open my $fh, '>:utf8', $meta_file or return;
    print $fh encode_json(\%meta);
    close $fh;
}

1;