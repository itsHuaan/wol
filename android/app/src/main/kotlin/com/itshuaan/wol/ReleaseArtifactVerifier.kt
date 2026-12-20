package com.itshuaan.wol

import android.content.Context
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.os.Build
import java.io.ByteArrayInputStream
import java.io.File
import java.security.MessageDigest
import java.security.Signature as CryptoSignature
import java.security.cert.CertificateFactory
import java.security.cert.X509Certificate

internal object ReleaseArtifactVerifier {
    const val EXPECTED_CERTIFICATE_SHA256 =
        "c5e18f63cca1c01b5ef4126422632e6a74942c54b7a7c5a805bbf3d7f7969d43"

    fun verifyReleaseManifest(
        context: Context,
        manifestBytes: ByteArray,
        signatureBytes: ByteArray,
    ): Boolean {
        if (manifestBytes.isEmpty() || manifestBytes.size > MAX_MANIFEST_BYTES ||
            signatureBytes.size != RSA_2048_SIGNATURE_BYTES
        ) {
            return false
        }

        return try {
            val certificate = installedReleaseCertificate(context) ?: return false
            val verifier = CryptoSignature.getInstance("SHA256withRSA")
            verifier.initVerify(certificate.publicKey)
            verifier.update(manifestBytes)
            verifier.verify(signatureBytes)
        } catch (_: Exception) {
            false
        }
    }

    fun verifyUpdateApk(
        context: Context,
        apkFile: File,
        expectedSha256: String,
        expectedVersion: String,
        expectedVersionCode: Long,
    ): Boolean {
        if (!apkFile.isFile || apkFile.length() <= 0L ||
            !SHA256_PATTERN.matches(expectedSha256) ||
            expectedVersion.isBlank() || expectedVersionCode <= 0L
        ) {
            return false
        }

        return try {
            if (sha256(apkFile) != expectedSha256.lowercase()) return false

            val packageInfo = getPackageArchiveInfo(context, apkFile.absolutePath)
                ?: return false
            if (packageInfo.packageName != context.packageName ||
                packageInfo.versionName != expectedVersion ||
                packageInfo.versionCodeAsLong() != expectedVersionCode
            ) {
                return false
            }

            val certificate = packageCertificate(packageInfo) ?: return false
            certificateSha256(certificate.encoded) == EXPECTED_CERTIFICATE_SHA256
        } catch (_: Exception) {
            false
        }
    }

    private fun installedReleaseCertificate(context: Context): X509Certificate? {
        val packageInfo = getInstalledPackageInfo(context) ?: return null
        val certificate = packageCertificate(packageInfo) ?: return null
        if (certificateSha256(certificate.encoded) != EXPECTED_CERTIFICATE_SHA256) {
            return null
        }
        return certificate
    }

    @Suppress("DEPRECATION")
    private fun packageCertificate(packageInfo: PackageInfo): X509Certificate? {
        val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            packageInfo.signingInfo?.apkContentsSigners
        } else {
            packageInfo.signatures
        } ?: return null
        if (signatures.size != 1) return null

        return CertificateFactory.getInstance("X.509")
            .generateCertificate(ByteArrayInputStream(signatures.single().toByteArray())) as? X509Certificate
    }

    @Suppress("DEPRECATION")
    private fun getInstalledPackageInfo(context: Context): PackageInfo? {
        val packageManager = context.packageManager
        val flags = signingFlags()
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.getPackageInfo(
                context.packageName,
                PackageManager.PackageInfoFlags.of(flags.toLong()),
            )
        } else {
            packageManager.getPackageInfo(context.packageName, flags)
        }
    }

    @Suppress("DEPRECATION")
    private fun getPackageArchiveInfo(context: Context, path: String): PackageInfo? {
        val packageManager = context.packageManager
        val flags = signingFlags()
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.getPackageArchiveInfo(
                path,
                PackageManager.PackageInfoFlags.of(flags.toLong()),
            )
        } else {
            packageManager.getPackageArchiveInfo(path, flags)
        }
    }

    @Suppress("DEPRECATION")
    private fun signingFlags(): Int = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
        PackageManager.GET_SIGNING_CERTIFICATES
    } else {
        PackageManager.GET_SIGNATURES
    }

    private fun PackageInfo.versionCodeAsLong(): Long =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) longVersionCode else versionCode.toLong()

    private fun sha256(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().buffered().use { input ->
            val buffer = ByteArray(BUFFER_SIZE)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                digest.update(buffer, 0, count)
            }
        }
        return digest.digest().toHexString()
    }

    private fun certificateSha256(certificate: ByteArray): String =
        MessageDigest.getInstance("SHA-256").digest(certificate).toHexString()

    private fun ByteArray.toHexString(): String = joinToString("") {
        (it.toInt() and 0xff).toString(16).padStart(2, '0')
    }

    private const val BUFFER_SIZE = 64 * 1024
    private const val MAX_MANIFEST_BYTES = 32 * 1024
    private const val RSA_2048_SIGNATURE_BYTES = 256
    private val SHA256_PATTERN = Regex("^[0-9a-fA-F]{64}$")
}
