requires "DBIx::Class::Schema::Loader" => "0";
# requires "OAuth2::Client" => "0";
# requires "Dancer2::Plugin::Auth::Extensible" => "0";
requires "Dancer2" => "2.0.1";
requires "Dancer2::Plugin::Auth::Tiny" => "0";
requires "Dancer2::Plugin::DBIC" => "0";
requires "Dancer2::Session::Memcached"           => "0";
requires "Moo" => "0";
requires "Data::UUID" => "0";
requires "JSON" => "0";
requires "Time::HiRes" => "0";
requires "DateTime" => "0";
requires "DateTime::Format::SQLite" => "0";
requires 'DBIx::Class::InflateColumn::DateTime' => "0";
# requires "Text::Markdown::Hoedown" => "0";
# requires "CommonMark" => "0";
# requires "Dancer2::Plugin::Auth::Extensible" => "0";
# Oude authenticatieplugin, kan na migratie verwijderd worden:
# requires "Dancer2::Plugin::Auth::OAuth" => "0";
requires "String::Util" => "0";
requires "Log::Log4perl" => "0";
requires "Log::Log4perl::Layout::JSON" => "0";
requires "Log::Any" => "0";
requires "Log::Any::Adapter::Log4perl" => "0";

requires "LWP::UserAgent" => "0";
requires "LWP::Protocol::https" => "0";

requires "Plack::Handler::Starman" => "0";
requires "Dancer2::Logger::Log4perl" => "0";

requires 'Imager';
requires 'Imager::File::GIF';
requires 'Imager::File::JPEG';
requires 'Imager::File::PNG';
requires 'Imager::File::WEBP';
requires 'Image::ExifTool';

requires 'Dotenv';

recommends "YAML"                    => "0";
recommends "URL::Encode::XS"         => "0";
recommends "CGI::Deurl::XS"          => "0";
recommends "CBOR::XS"                => "0";
recommends "YAML::XS"                => "0";
recommends "Class::XSAccessor"       => "0";
recommends "Crypt::URandom"          => "0";
recommends "HTTP::XSCookies"         => "0";
recommends "HTTP::XSHeaders"         => "0";
recommends "Math::Random::ISAAC::XS" => "0";
recommends "MooX::TypeTiny"          => "0";
recommends "Type::Tiny::XS"          => "0";
recommends "Unicode::UTF8"           => "0";

feature 'accelerate', 'Accelerate Dancer2 app performance with XS modules' => sub {
    requires "URL::Encode::XS"         => "0";
    requires "CGI::Deurl::XS"          => "0";
    requires "YAML::XS"                => "0";
    requires "Class::XSAccessor"       => "0";
    requires "Cpanel::JSON::XS"        => "0";
    requires "Crypt::URandom"          => "0";
    requires "HTTP::XSCookies"         => "0";
    requires "HTTP::XSHeaders"         => "0";
    requires "Math::Random::ISAAC::XS" => "0";
    requires "MooX::TypeTiny"          => "0";
    requires "Type::Tiny::XS"          => "0";
    requires "Unicode::UTF8"           => "0";
};

on "test" => sub {
    requires "Test::More"            => "0";
    requires "HTTP::Request::Common" => "0";
};
on "develop" => sub {
    requires "Dancer2::Logger::Console::Colored" => "0";
    requires "Dancer2::Plugin::NYTProf" => "0";
};
