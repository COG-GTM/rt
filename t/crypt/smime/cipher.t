use strict;
use warnings;

use RT::Test::Crypt SMIME => 1, tests => undef;
use IPC::Run3 'run3';

RT::Test::Crypt->smime_import_key( 'sender@example.com' );
RT::Test::Crypt->smime_import_key( 'root@example.com' );

sub encrypted_cipher {
    my $mime = MIME::Entity->build(
        From    => 'sender@example.com',
        To      => 'root@example.com',
        Type    => 'text/plain',
        Data    => ["this is body\n"],
    );

    my %res = RT::Crypt::SMIME->SignEncrypt(
        Entity     => $mime,
        Signer     => 'sender@example.com',
        Recipients => ['root@example.com'],
        Sign       => 0,
        Encrypt    => 1,
    );
    is( $res{exit_code}, 0, 'encrypted message' );

    my ( $pk7, $asn1, $err );
    run3( [ RT::Crypt::SMIME->OpenSSLPath, qw(smime -pk7out) ], \$mime->as_string, \$pk7, \$err );
    ok( $pk7, 'got pkcs7 structure' );
    run3( [ RT::Crypt::SMIME->OpenSSLPath, qw(asn1parse) ], \$pk7, \$asn1, \$err );

    my ($cipher) = $asn1 =~ /OBJECT\s*:(aes-\d+-\w+)/;
    return $cipher;
}

is( RT->Config->Get('SMIME')->{Cipher}, 'aes-256-cbc', 'default config cipher is aes-256-cbc' );
is( encrypted_cipher(), 'aes-256-cbc', 'messages are encrypted with aes-256-cbc by default' );

delete RT->Config->Get('SMIME')->{Cipher};
is( encrypted_cipher(), 'aes-256-cbc', 'aes-256-cbc is the fallback when Cipher is unset' );

RT->Config->Get('SMIME')->{Cipher} = 'aes-128-cbc';
is( encrypted_cipher(), 'aes-128-cbc', 'Cipher option is still honored' );

done_testing;
