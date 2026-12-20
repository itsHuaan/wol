import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.Key;
import java.security.KeyStore;
import java.security.MessageDigest;
import java.security.PrivateKey;
import java.security.Signature;
import java.security.cert.Certificate;
import java.util.Base64;
import java.util.List;

public final class SignReleaseManifest {
    private static final String EXPECTED_CERTIFICATE_SHA256 =
            "c5e18f63cca1c01b5ef4126422632e6a74942c54b7a7c5a805bbf3d7f7969d43";

    private SignReleaseManifest() {}

    public static void main(String[] args) throws Exception {
        boolean verifyKeystoreOnly = args.length == 2 && "--verify-keystore".equals(args[0]);
        if (!verifyKeystoreOnly && args.length != 3) {
            throw new IllegalArgumentException("Expected keystore, manifest, and signature paths.");
        }

        char[] storePassword = requiredEnvironmentVariable("STORE_PASS").toCharArray();
        char[] keyPassword = requiredEnvironmentVariable("KEY_PASS").toCharArray();
        String keyAlias = requiredEnvironmentVariable("KEY_ALIAS");
        Path keystorePath = Path.of(args[verifyKeystoreOnly ? 1 : 0]);
        KeyStore keyStore = loadKeyStore(keystorePath, storePassword);
        Certificate certificate = keyStore.getCertificate(keyAlias);
        if (certificate == null) {
            throw new IllegalStateException("The release keystore has no certificate for the configured alias.");
        }
        String certificateSha256 = sha256(certificate.getEncoded());
        if (!certificateSha256.equals(EXPECTED_CERTIFICATE_SHA256)) {
            throw new IllegalStateException(
                    "Release keystore certificate SHA-256 mismatch. Found " + certificateSha256
                            + "; expected " + EXPECTED_CERTIFICATE_SHA256 + ".");
        }

        Key key = keyStore.getKey(keyAlias, keyPassword);
        if (!(key instanceof PrivateKey privateKey)) {
            throw new IllegalStateException("The release keystore has no signing private key.");
        }
        if (verifyKeystoreOnly) {
            System.out.println("Release keystore certificate SHA-256: " + certificateSha256);
            return;
        }

        byte[] manifest = Files.readAllBytes(Path.of(args[1]));
        Signature signer = Signature.getInstance("SHA256withRSA");
        signer.initSign(privateKey);
        signer.update(manifest);
        byte[] signedBytes = signer.sign();

        Signature verifier = Signature.getInstance("SHA256withRSA");
        verifier.initVerify(certificate.getPublicKey());
        verifier.update(manifest);
        if (!verifier.verify(signedBytes)) {
            throw new IllegalStateException("Release manifest signature verification failed.");
        }

        Files.writeString(
                Path.of(args[2]),
                Base64.getEncoder().encodeToString(signedBytes),
                StandardCharsets.US_ASCII);
        System.out.println("Release manifest signed and verified with the pinned release certificate.");
    }

    private static KeyStore loadKeyStore(Path path, char[] password) throws Exception {
        Exception lastError = null;
        for (String type : List.of("JKS", "PKCS12")) {
            try {
                KeyStore keyStore = KeyStore.getInstance(type);
                try (InputStream input = Files.newInputStream(path)) {
                    keyStore.load(input, password);
                }
                return keyStore;
            } catch (Exception error) {
                lastError = error;
            }
        }
        throw new IllegalStateException("Could not read the release keystore.", lastError);
    }

    private static String requiredEnvironmentVariable(String name) {
        String value = System.getenv(name);
        if (value == null || value.isBlank()) {
            throw new IllegalStateException("Required release signing environment is missing: " + name);
        }
        return value;
    }

    private static String sha256(byte[] bytes) throws Exception {
        byte[] digest = MessageDigest.getInstance("SHA-256").digest(bytes);
        StringBuilder result = new StringBuilder(digest.length * 2);
        for (byte value : digest) {
            result.append(String.format("%02x", value & 0xff));
        }
        return result.toString();
    }
}
