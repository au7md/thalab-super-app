package com.au7md.thalab_app

import android.os.Build
import android.os.Handler
import android.os.Looper
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyInfo
import android.security.keystore.KeyPermanentlyInvalidatedException
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec

/**
 * مفاتيح Android Keystore للجيب السري: AES-256-GCM غير قابلة
 * للتصدير، StrongBox حيث توفر وإلا TEE/برمجي بحسب الجهاز.
 *
 * - مفتاح الجهاز (device): يلفّ pepper ظرف v3. بلا شرط بصمة لأن
 *   PIN عامل المصادقة في مساره، لكنه مربوط بجهاز مفتوح القفل
 *   (API 28+) فلا يعمل أوراكل فك والهاتف مقفل.
 * - مفتاح البصمة (bio): يلفّ DEK، وفكّه مشروط بمصادقة بصمة قوية
 *   لكل عملية عبر CryptoObject، ويُبطَل عند تسجيل بصمة جديدة
 *   فيرجع الفتح لـPIN ثم يُعاد اللف بمفتاح جديد.
 *
 * صيغة الملفوف: base64(iv ‏12 بايت | ciphertext | tag ‏16 بايت).
 * لا مفتاح ولا سرّ صريح يغادر Keystore إلا pepper/DEK بعد فك
 * مشروع داخل عملية التطبيق نفسها، ولا يُسجَّل أي منهما.
 *
 * الخيوط (سبب تعليق «جارٍ التحقق»): معالج MethodChannel يعمل
 * على خيط أندرويد الرئيسي، وعمليات Keystore — خصوصًا توليد
 * مفتاح StrongBox أول مرة وفكّه — بطيئة وقد تأخذ ثوانيَ. كانت
 * تُنفَّذ متزامنة على الرئيسي فتتجمد الواجهة كلها (مؤشر التحقق
 * نفسه) وتبدو معلّقة. الآن كل عملية Keystore على منفّذ خلفي
 * واحد متسلسل (يمنع أيضًا سباق توليد مفتاحين لنفس الاسم يطمس
 * أحدهما الآخر فيضيع pepper ملفوف بالأول)، والردّ دائمًا مرة
 * واحدة على الخيط الرئيسي كما تشترط MethodChannel. موجّه
 * البصمة وحده يُعرض على الرئيسي، وتهيئة Cipher وفكّها خلفيًا.
 * أي مسار — نجاح/خطأ/إلغاء/نشاط منتهٍ/استثناء عرض الموجّه —
 * يردّ مرة واحدة، فلا قناة صامتة تعلّق Dart بلا نهاية؛ وDart
 * فوق ذلك له مهلاته الخاصة إن عالق Keystore نفسه نيتفًا.
 */
object VaultKeystoreChannel {
    private const val CHANNEL = "com.au7md.thalab_app/vault_keystore"
    private const val DEVICE_ALIAS = "thalab_vault_device_v1"
    private const val BIO_ALIAS = "thalab_vault_bio_v1"
    private const val TRANSFORMATION = "AES/GCM/NoPadding"
    private const val IV_LEN = 12
    private const val TAG_BITS = 128

    private val mainHandler = Handler(Looper.getMainLooper())

    /** منفّذ واحد: تسلسل كامل لعمليات المفتاحين بلا سباق توليد. */
    private val executor = Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "thalab-vault-keystore").apply { isDaemon = true }
    }

    /** موجّه بصمة واحد في المرة: ثانٍ متزامن يُرفض فورًا بدل
     *  أن يطمس الأول ويترك Dart منتظرًا ردًّا لا يأتي. */
    private val promptInFlight = AtomicBoolean(false)

    fun register(flutterEngine: FlutterEngine, activity: FragmentActivity) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "wrapPepper", "unwrapPepper", "wrapDek",
                    "deleteKeys", "deviceKeySecurityLevel" ->
                        runKeystore(call, result)
                    "unwrapDekBiometric" -> unwrapDekBiometric(
                        activity,
                        call.argument<String>("data"),
                        call.argument<String>("title") ?: "",
                        call.argument<String>("subtitle") ?: "",
                        call.argument<String>("negative") ?: "",
                        result
                    )
                    else -> result.notImplemented()
                }
            }
    }

    /** ينفّذ عملية Keystore خلفيًا ويردّ مرة واحدة على الرئيسي. */
    private fun runKeystore(call: MethodCall, result: MethodChannel.Result) {
        val answered = AtomicBoolean(false)
        fun reply(action: (MethodChannel.Result) -> Unit) {
            if (answered.compareAndSet(false, true)) {
                mainHandler.post { action(result) }
            }
        }
        executor.execute {
            try {
                val value: Any? = when (call.method) {
                    "wrapPepper" -> encrypt(
                        getOrCreateKey(DEVICE_ALIAS, authRequired = false),
                        decodeArg(call.argument<String>("data"))
                    )
                    "unwrapPepper" -> Base64.encodeToString(
                        decrypt(
                            getOrCreateKey(DEVICE_ALIAS, authRequired = false),
                            decodeArg(call.argument<String>("data"))
                        ),
                        Base64.NO_WRAP
                    )
                    "wrapDek" -> wrapDek(decodeArg(call.argument<String>("data")))
                    "deleteKeys" -> {
                        val ks = keyStore()
                        for (alias in listOf(DEVICE_ALIAS, BIO_ALIAS)) {
                            if (ks.containsAlias(alias)) ks.deleteEntry(alias)
                        }
                        true
                    }
                    "deviceKeySecurityLevel" -> securityLevel(
                        getOrCreateKey(DEVICE_ALIAS, authRequired = false)
                    )
                    else -> null
                }
                reply { it.success(value) }
            } catch (e: KeyPermanentlyInvalidatedException) {
                reply { it.error("key_invalidated", e.message, null) }
            } catch (e: Exception) {
                reply { it.error("keystore_failed", e.message, null) }
            }
        }
    }

    private fun keyStore(): KeyStore =
        KeyStore.getInstance("AndroidKeyStore").apply { load(null) }

    private fun getOrCreateKey(alias: String, authRequired: Boolean): SecretKey {
        val ks = keyStore()
        (ks.getKey(alias, null) as? SecretKey)?.let { return it }
        return generateKey(alias, authRequired, strongBox = true)
            ?: generateKey(alias, authRequired, strongBox = false)
            ?: throw IllegalStateException("Keystore key generation failed: $alias")
    }

    /**
     * يعيد null عند تعذر StrongBox بأي صورة، فيُعاد التوليد
     * بدونه (TEE/برمجي بنفس شروط المصادقة): بعض الأجهزة ترمي
     * استثناءات غير ProviderException عند تركيبة StrongBox مع
     * unlockedDeviceRequired/مصادقة لكل عملية، وكان ذلك يُسقط
     * الإنشاء كله لحزمة v1 الأضعف أو يكسر لفّ البصمة. مفتاح
     * Keystore بلا StrongBox أقوى بكثير من الرجوع لـv1.
     * لم يُلفّ أي سرّ بعد عند هذه النقطة، فاستبدال الاسم آمن.
     */
    private fun generateKey(alias: String, authRequired: Boolean, strongBox: Boolean): SecretKey? {
        if (strongBox && Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return null
        val builder = KeyGenParameterSpec.Builder(
            alias,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .setRandomizedEncryptionRequired(true)
        if (strongBox && Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            builder.setIsStrongBoxBacked(true)
        }
        if (authRequired) {
            builder.setUserAuthenticationRequired(true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                // صفر = مصادقة لكل عملية، بصمة قوية فقط.
                builder.setUserAuthenticationParameters(
                    0, KeyProperties.AUTH_BIOMETRIC_STRONG
                )
            } else {
                @Suppress("DEPRECATION")
                builder.setUserAuthenticationValidityDurationSeconds(-1)
            }
            // تسجيل بصمة جديدة يُبطل المفتاح: فتح PIN ثم إعادة لف.
            builder.setInvalidatedByBiometricEnrollment(true)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            builder.setUnlockedDeviceRequired(true)
        }
        return try {
            val generator = KeyGenerator.getInstance(
                KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore"
            )
            generator.init(builder.build())
            generator.generateKey()
        } catch (e: Exception) {
            if (strongBox) null else throw e
        }
    }

    private fun encrypt(key: SecretKey, plain: ByteArray): String {
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.ENCRYPT_MODE, key)
        val iv = cipher.iv
        require(iv.size == IV_LEN) { "Unexpected GCM IV length" }
        return Base64.encodeToString(iv + cipher.doFinal(plain), Base64.NO_WRAP)
    }

    private fun decrypt(key: SecretKey, wrapped: ByteArray): ByteArray {
        val cipher = decryptCipher(key, wrapped)
        return cipher.doFinal(wrapped.copyOfRange(IV_LEN, wrapped.size))
    }

    private fun decryptCipher(key: SecretKey, wrapped: ByteArray): Cipher {
        require(wrapped.size > IV_LEN + TAG_BITS / 8) { "Wrapped blob too short" }
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(
            Cipher.DECRYPT_MODE, key,
            GCMParameterSpec(TAG_BITS, wrapped.copyOfRange(0, IV_LEN))
        )
        return cipher
    }

    /**
     * لفّ DEK للبصمة. مفتاح مُبطَل بتسجيل بصمة جديدة يُحذف ويُعاد
     * توليده هنا بأمان: DEK حاضر صريحًا في العملية بعد فتح PIN،
     * والملفوف القديم قابل للاستبدال. مفتاح الجهاز لا يُعامل هكذا
     * أبدًا لأن ظرف v3 القائم يعتمد عليه.
     */
    private fun wrapDek(dek: ByteArray): String {
        return try {
            encrypt(getOrCreateKey(BIO_ALIAS, authRequired = true), dek)
        } catch (e: KeyPermanentlyInvalidatedException) {
            val ks = keyStore()
            if (ks.containsAlias(BIO_ALIAS)) ks.deleteEntry(BIO_ALIAS)
            encrypt(getOrCreateKey(BIO_ALIAS, authRequired = true), dek)
        }
    }

    private fun unwrapDekBiometric(
        activity: FragmentActivity,
        dataB64: String?,
        title: String,
        subtitle: String,
        negative: String,
        result: MethodChannel.Result
    ) {
        // عنوان/زر سلبي فارغ يجعل BiometricPrompt يرمي عند البناء:
        // ردّ خطأ فوري بدل استثناء على خيط الواجهة أو انتظار صامت.
        if (title.isBlank() || negative.isBlank()) {
            mainHandler.post {
                result.error("biometric_invalid_prompt", "Blank prompt text", null)
            }
            return
        }
        if (!promptInFlight.compareAndSet(false, true)) {
            mainHandler.post {
                result.error("biometric_busy", "Biometric prompt already showing", null)
            }
            return
        }
        val answered = AtomicBoolean(false)
        fun answerOnce(action: (MethodChannel.Result) -> Unit) {
            if (answered.compareAndSet(false, true)) {
                promptInFlight.set(false)
                mainHandler.post { action(result) }
            }
        }
        // تهيئة Cipher بمفتاح مشروط بالبصمة عملية Keystore بطيئة
        // (StrongBox): خلفيًا، لا على خيط الواجهة.
        executor.execute {
            val wrapped: ByteArray
            val cipher: Cipher
            try {
                wrapped = decodeArg(dataB64)
                cipher = decryptCipher(
                    getOrCreateKey(BIO_ALIAS, authRequired = true), wrapped
                )
            } catch (e: KeyPermanentlyInvalidatedException) {
                answerOnce { it.error("key_invalidated", e.message, null) }
                return@execute
            } catch (e: Exception) {
                answerOnce { it.error("keystore_failed", e.message, null) }
                return@execute
            }
            mainHandler.post {
                if (activity.isFinishing || activity.isDestroyed) {
                    // لا موجّه على نشاط منتهٍ: إلغاء صريح يرجع بـPIN.
                    answerOnce { it.success(null) }
                    return@post
                }
                try {
                    val prompt = BiometricPrompt(
                        activity,
                        ContextCompat.getMainExecutor(activity),
                        object : BiometricPrompt.AuthenticationCallback() {
                            override fun onAuthenticationSucceeded(
                                authResult: BiometricPrompt.AuthenticationResult
                            ) {
                                // فكّ StrongBox نفسه خلفيًا أيضًا،
                                // والردّ على الرئيسي مرة واحدة.
                                executor.execute {
                                    try {
                                        val authedCipher =
                                            authResult.cryptoObject?.cipher
                                                ?: throw IllegalStateException(
                                                    "Missing CryptoObject cipher"
                                                )
                                        val dek = authedCipher.doFinal(
                                            wrapped.copyOfRange(IV_LEN, wrapped.size)
                                        )
                                        answerOnce {
                                            it.success(
                                                Base64.encodeToString(
                                                    dek, Base64.NO_WRAP
                                                )
                                            )
                                        }
                                    } catch (e: Exception) {
                                        answerOnce {
                                            it.error(
                                                "keystore_failed", e.message, null
                                            )
                                        }
                                    }
                                }
                            }

                            override fun onAuthenticationError(
                                errorCode: Int, errString: CharSequence
                            ) {
                                answerOnce {
                                    // إلغاء المستخدم/الزر السلبي ليس خطأ:
                                    // Dart يعرض PIN.
                                    if (errorCode == BiometricPrompt.ERROR_USER_CANCELED ||
                                        errorCode == BiometricPrompt.ERROR_NEGATIVE_BUTTON ||
                                        errorCode == BiometricPrompt.ERROR_CANCELED
                                    ) {
                                        it.success(null)
                                    } else {
                                        it.error(
                                            "biometric_error_$errorCode",
                                            errString.toString(), null
                                        )
                                    }
                                }
                            }
                            // onAuthenticationFailed: محاولة بصمة خاطئة،
                            // الموجّه يبقى مفتوحًا ولا ردّ بعد.
                        }
                    )
                    val info = BiometricPrompt.PromptInfo.Builder()
                        .setTitle(title)
                        .setSubtitle(subtitle)
                        .setNegativeButtonText(negative)
                        .setAllowedAuthenticators(
                            BiometricManager.Authenticators.BIOMETRIC_STRONG
                        )
                        .build()
                    prompt.authenticate(info, BiometricPrompt.CryptoObject(cipher))
                } catch (e: Exception) {
                    // عرض الموجّه نفسه فشل: ردّ فوري بدل قناة صامتة.
                    answerOnce { it.error("biometric_failed", e.message, null) }
                }
            }
        }
    }

    private fun securityLevel(key: SecretKey): String {
        return try {
            val factory = SecretKeyFactory.getInstance(key.algorithm, "AndroidKeyStore")
            val info = factory.getKeySpec(key, KeyInfo::class.java) as KeyInfo
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                when (info.securityLevel) {
                    KeyProperties.SECURITY_LEVEL_STRONGBOX -> "strongbox"
                    KeyProperties.SECURITY_LEVEL_TRUSTED_ENVIRONMENT -> "trustedEnvironment"
                    KeyProperties.SECURITY_LEVEL_SOFTWARE -> "software"
                    else -> "unknown"
                }
            } else {
                @Suppress("DEPRECATION")
                if (info.isInsideSecureHardware) "trustedEnvironment" else "software"
            }
        } catch (e: Exception) {
            "unknown"
        }
    }

    private fun decodeArg(value: String?): ByteArray {
        require(!value.isNullOrEmpty()) { "Missing data argument" }
        return Base64.decode(value, Base64.NO_WRAP)
    }
}
