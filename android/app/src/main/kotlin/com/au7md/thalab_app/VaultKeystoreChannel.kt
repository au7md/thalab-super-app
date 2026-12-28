package com.au7md.thalab_app

import android.os.Build
import android.os.Handler
import android.os.SystemClock
import android.os.Looper
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyInfo
import android.security.keystore.KeyPermanentlyInvalidatedException
import android.security.keystore.UserNotAuthenticatedException
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.security.InvalidKeyException
import java.security.KeyStore
import java.util.concurrent.ExecutionException
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.TimeoutException
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.locks.ReentrantLock
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.PBEKeySpec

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
 * مشروع داخل عملية التطبيق نفسه، ولا يُسجَّل أي منهما.
 *
 * الخيوط والتعليق: معالج MethodChannel يعمل على خيط أندرويد
 * الرئيسي، وعمليات Keystore بطيئة، فكلها خلفية والردّ مرة
 * واحدة على الرئيسي. المنفّذ الأحادي السابق كان نقطة تسميم
 * واحدة: توليد StrongBox عالق على جهاز بعينه يحبس كل عملية
 * بعده (فك pepper وتهيئة بصمة وحذف) طوال عمر العملية، ومهلة
 * Dart لا تلغي العمل الأصلي فتتراكم المحاولات خلفه ولا يفتح
 * الجيب أبدًا. الآن:
 * - مجمّع خيوط، وقفل لكل عائلة مفتاح (جهاز/بصمة) بانتظار
 *   محدود: الانشغال يردّ keystore_busy فورًا بدل طابور صامت،
 *   وDart يعامله مهلة قابلة للمحاولة لا غياب Keystore.
 * - توليد StrongBox بحارس زمني: تجاوزه أو فشله يولّد مفتاح
 *   TEE/برمجيًا باسم احتياطي منفصل (v2) بنفس شروط المصادقة،
 *   فلا يطمس توليدٌ عالق يكتمل متأخرًا المفتاحَ الاحتياطي ولا
 *   يضيع pepper ملفوف به. الفك يجرّب الاسمين الموجودين.
 *   هذا نفس رجوع «لا StrongBox» القائم عند الاستثناء، ممتدًا
 *   لحالة التعليق، ولا يرجع أبدًا لحزمة PIN وحدها.
 * - لفّ/فك/تهيئة StrongBox نفسها بحارس زمني أيضًا: تعليق
 *   الرئيسي يجرّب الاحتياطي، ونجاح الاحتياطي يجعله الأول في
 *   هذه العملية فلا تتكرر كلفة التعليق كل فتح.
 * - الفك والتشخيص لا يولّدان مفتاحًا أبدًا: غياب المفتاح خطأ
 *   صريح، لا توليد StrongBox جديد يحجب فقدان المفتاح الحقيقي
 *   أو يعلّق فتح ظرف قائم.
 * أي مسار — نجاح/خطأ/إلغاء/نشاط منتهٍ/استثناء عرض الموجّه —
 * يردّ مرة واحدة، فلا قناة صامتة تعلّق Dart بلا نهاية.
 */
object VaultKeystoreChannel {
    private const val CHANNEL = "com.au7md.thalab_app/vault_keystore"
    private const val DEVICE_ALIAS = "thalab_vault_device_v1"
    private const val DEVICE_ALIAS_FALLBACK = "thalab_vault_device_v2"
    private const val BIO_ALIAS = "thalab_vault_bio_v1"
    private const val BIO_ALIAS_FALLBACK = "thalab_vault_bio_v2"
    private const val TRANSFORMATION = "AES/GCM/NoPadding"
    private const val IV_LEN = 12
    private const val TAG_BITS = 128

    /** سقف توليد مفتاح واحد قبل الرجوع للاحتياطي/الانشغال. */
    private const val GEN_TIMEOUT_MS = 5000L

    /** سقف عملية لفّ/فك واحدة قبل تجربة الاحتياطي/الانشغال. */
    private const val OP_TIMEOUT_MS = 5000L

    /** فك ظرف قائم: صبر أطول بكثير، فالاحتياطي لا ينفع ظرفًا
     *  ملفوفًا بالرئيسي، وقتل فك سليم بطيء عند 5ث يعني
     *  «لا تفتح أبدًا» رغم سلامة المفتاح. داخل مهلة Dart ‏25ث. */
    private const val UNWRAP_TIMEOUT_MS = 20000L

    /** سقف انتظار قفل عائلة مفتاح قبل ردّ انشغال صريح. */
    private const val LOCK_WAIT_MS = 3000L

    private val mainHandler = Handler(Looper.getMainLooper())

    /** مجمّع خلفي: عملية عالقة لا تحبس عائلة المفتاح الأخرى. */
    private val pool = Executors.newCachedThreadPool { runnable ->
        Thread(runnable, "thalab-vault-keystore").apply { isDaemon = true }
    }

    /** تسلسل داخل كل عائلة فقط: يمنع سباق توليد لنفس الاسم. */
    private val deviceLock = ReentrantLock()
    private val bioLock = ReentrantLock()

    /** StrongBox فشل/علّق في هذه العملية: لا إعادة محاولة معه. */
    private val deviceStrongBoxBroken = AtomicBoolean(false)
    private val bioStrongBoxBroken = AtomicBoolean(false)

    /** المفتاح الرئيسي علّق في عملية ونجح الاحتياطي: تجاوزه. */
    private val deviceMainBroken = AtomicBoolean(false)
    private val bioMainBroken = AtomicBoolean(false)

    /** موجّه بصمة واحد في المرة: ثانٍ متزامن يُرفض فورًا بدل
     *  أن يطمس الأول ويترك Dart منتظرًا ردًّا لا يأتي. */
    private val promptInFlight = AtomicBoolean(false)

    /** بداية الموجّه الجاري: ردّ نظام ضائع (نشاط أُعيد إنشاؤه
     *  والموجّه معروض مثلًا) كان يترك العلم مرفوعًا للأبد فلا
     *  يظهر أي موجّه بعدها في عمر العملية. بعد السقف يُهجر
     *  العلم ويُسمح بموجّه جديد. */
    @Volatile
    private var promptSinceMs = 0L
    private const val PROMPT_STALE_MS = 90000L

    /** انشغال مؤقت صريح: Dart يعامله مهلة قابلة للمحاولة. */
    private class KeystoreBusyException(message: String) :
        Exception(message)

    /** مفتاح مفقود/مُبطَل: كود مميز لا «رقم غلط» ولا انشغال. */
    private class KeystoreMissingException(message: String) :
        Exception(message)

    /** توليد جارٍ لكل اسم: ثانٍ لنفس الاسم ينضم له ولا يطمسه
     *  اكتمال متأخر بعد لفّ سرّ بالمفتاح الأحدث. */
    private val genInFlight =
        ConcurrentHashMap<String, java.util.concurrent.Future<SecretKey?>>()

    /** أحدث نشاط مسجّل: إعادة إنشاء النشاط تحدّثه، فلا موجّه
     *  على نشاط منتهٍ محفوظ من تسجيل قديم. */
    @Volatile
    private var activityRef: FragmentActivity? = null

    fun register(flutterEngine: FlutterEngine, activity: FragmentActivity) {
        activityRef = activity
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // عداد رتيب منذ الإقلاع شاملًا النوم لقفل
                    // المحاولات (M-04): قراءة فورية بلا Keystore
                    // ولا خيط خلفي، ولا يمسّه تغيير ساعة الحائط.
                    "elapsedRealtimeMs" ->
                        result.success(SystemClock.elapsedRealtime())
                    "wrapPepper", "unwrapPepper", "wrapDek",
                    "deleteKeys", "deviceKeySecurityLevel",
                    "derivePinKey", "biometricStatus" ->
                        runKeystore(call, result)
                    "wrapDekBiometric" -> wrapDekBiometric(
                        activityRef ?: activity,
                        call.argument<String>("data"),
                        call.argument<String>("title") ?: "",
                        call.argument<String>("subtitle") ?: "",
                        call.argument<String>("negative") ?: "",
                        result
                    )
                    "unwrapDekBiometric" -> unwrapDekBiometric(
                        activityRef ?: activity,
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
        pool.execute {
            // القفل للفّ/التوليد فقط: الفك والتشخيص قراءة لا تولّد
            // ولا تكتب، وحبسها خلف لفّ عالق كان يعلّق فتح الرقم
            // الصحيح رغم أن فكّه نفسه سليم. deleteKeys بلا قفل.
            val lock = when (call.method) {
                "wrapPepper" -> deviceLock
                "wrapDek" -> bioLock
                else -> null
            }
            var locked = false
            try {
                if (lock != null) {
                    locked = lock.tryLock(LOCK_WAIT_MS, TimeUnit.MILLISECONDS)
                    if (!locked) {
                        throw KeystoreBusyException("Keystore busy: ${call.method}")
                    }
                }
                val value: Any? = when (call.method) {
                    "wrapPepper" -> wrapPepper(
                        decodeArg(call.argument<String>("data"))
                    )
                    "unwrapPepper" -> Base64.encodeToString(
                        unwrapPepper(decodeArg(call.argument<String>("data"))),
                        Base64.NO_WRAP
                    )
                    "wrapDek" -> wrapDek(decodeArg(call.argument<String>("data")))
                    "deleteKeys" -> {
                        // حذف بلا قفل قد يكتمل بعد إنشاء جديد
                        // فيحذف مفتاحه: قفلا العائلتين معًا.
                        val dLocked = deviceLock.tryLock(
                            LOCK_WAIT_MS, TimeUnit.MILLISECONDS
                        )
                        val bLocked = if (dLocked) {
                            bioLock.tryLock(LOCK_WAIT_MS, TimeUnit.MILLISECONDS)
                        } else false
                        if (!dLocked || !bLocked) {
                            if (dLocked) deviceLock.unlock()
                            throw KeystoreBusyException("Keystore busy: delete")
                        }
                        try {
                        val ks = keyStore()
                        for (alias in listOf(
                            DEVICE_ALIAS, DEVICE_ALIAS_FALLBACK,
                            BIO_ALIAS, BIO_ALIAS_FALLBACK
                        )) {
                            // أفضل جهد لكل اسم بحارس: حذف عالق لا
                            // يحبس بقية المسح ولا ردّ القناة.
                            withWatchdog {
                                if (ks.containsAlias(alias)) {
                                    ks.deleteEntry(alias)
                                }
                                true
                            }
                        }
                        true
                        } finally {
                            bioLock.unlock()
                            deviceLock.unlock()
                        }
                    }
                    "deviceKeySecurityLevel" -> {
                        val key = existingKeyWatchdog(DEVICE_ALIAS).value
                            ?: existingKeyWatchdog(DEVICE_ALIAS_FALLBACK).value
                        if (key == null) "unknown" else securityLevel(key)
                    }
                    "derivePinKey" -> derivePinKey(
                        call.argument<String>("pin"),
                        call.argument<String>("salt"),
                        call.argument<Int>("iterations")
                    )
                    "biometricStatus" -> biometricStatus()
                    else -> null
                }
                reply { it.success(value) }
            } catch (e: KeystoreBusyException) {
                reply { it.error("keystore_busy", e.message, null) }
            } catch (e: KeystoreMissingException) {
                reply { it.error("key_missing", e.message, null) }
            } catch (e: KeyPermanentlyInvalidatedException) {
                reply { it.error("key_invalidated", e.message, null) }
            } catch (e: Exception) {
                reply { it.error("keystore_failed", e.message, null) }
            } finally {
                if (locked) lock?.unlock()
            }
        }
    }

    private fun keyStore(): KeyStore =
        KeyStore.getInstance("AndroidKeyStore").apply { load(null) }

    /** مفتاح موجود فقط، بلا توليد: الفك لا يصنع مفتاحًا جديدًا. */
    private fun existingKey(alias: String): SecretKey? {
        return try {
            keyStore().getKey(alias, null) as? SecretKey
        } catch (e: Exception) {
            null
        }
    }

    /** بحث مفتاح موجود بحارس: تعليق Keystore نفسه لا يحبس الردّ. */
    private fun existingKeyWatchdog(alias: String): WatchResult<SecretKey?> =
        withWatchdog { existingKey(alias) }

    private fun deviceKeyForWrap(): Pair<String, SecretKey> = keyForWrap(
        DEVICE_ALIAS, DEVICE_ALIAS_FALLBACK,
        authRequired = false,
        strongBoxBroken = deviceStrongBoxBroken,
        mainBroken = deviceMainBroken
    )

    private fun bioKeyForWrap(): Pair<String, SecretKey> = keyForWrap(
        BIO_ALIAS, BIO_ALIAS_FALLBACK,
        authRequired = true,
        strongBoxBroken = bioStrongBoxBroken,
        mainBroken = bioMainBroken
    )

    /** مفتاح احتياطي موجود أو مولّد بلا StrongBox بحارس زمني. */
    private fun fallbackKeyForWrap(
        fallbackAlias: String,
        authRequired: Boolean
    ): Pair<String, SecretKey> {
        val existing = existingKeyWatchdog(fallbackAlias)
        existing.value?.let { return fallbackAlias to it }
        if (existing.timedOut) {
            // قد يوجد مفتاح احتياطي تعذّر بحثه: توليد فوقه
            // يطمسه، فانشغال قابل للمحاولة بدل مخاطرة فقد.
            throw KeystoreBusyException("Vault key lookup timed out")
        }
        val fallback = generateWithWatchdog(fallbackAlias, authRequired, false)
        fallback.key?.let { return fallbackAlias to it }
        if (fallback.timedOut) {
            throw KeystoreBusyException("Keystore key generation timed out")
        }
        throw fallback.error
            ?: IllegalStateException(
                "Keystore key generation failed: $fallbackAlias"
            )
    }

    /**
     * مفتاح للفّ: الموجود أولًا (رئيسي ثم احتياطي)، وإلا توليد
     * StrongBox بالاسم الرئيسي بحارس زمني، وعند فشله/تعليقه
     * توليد بلا StrongBox بالاسم الاحتياطي المنفصل. فصل الاسمين
     * يمنع توليدًا عالقًا يكتمل متأخرًا من طمس الاحتياطي الذي
     * لُفّت به أسرار قائمة. تعليق الاحتياطي نفسه انشغال صريح
     * قابل للمحاولة، وفشله الحقيقي خطأ Keystore كما كان.
     */
    private fun keyForWrap(
        alias: String,
        fallbackAlias: String,
        authRequired: Boolean,
        strongBoxBroken: AtomicBoolean,
        mainBroken: AtomicBoolean
    ): Pair<String, SecretKey> {
        if (mainBroken.get()) {
            return fallbackKeyForWrap(fallbackAlias, authRequired)
        }
        val mainExisting = existingKeyWatchdog(alias)
        mainExisting.value?.let { return alias to it }
        if (mainExisting.timedOut) {
            return fallbackKeyForWrap(fallbackAlias, authRequired)
        }
        val fallbackExisting = existingKeyWatchdog(fallbackAlias)
        fallbackExisting.value?.let { return fallbackAlias to it }
        // تعليق بحث الاحتياطي لا يمنع توليد الرئيسي الغائب
        // قطعًا؛ فإن فشل التوليد رجعنا للاحتياطي بانشغاله الصريح.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) {
            // لا StrongBox قبل API 28 أصلًا: الاسم الرئيسي مباشرة.
            val key = generateKey(alias, authRequired, strongBox = false)
                ?: throw IllegalStateException(
                    "Keystore key generation failed: $alias"
                )
            return alias to key
        }
        if (!strongBoxBroken.get()) {
            val strongBox = generateWithWatchdog(alias, authRequired, true)
            if (strongBox.key != null) return alias to strongBox.key
            strongBoxBroken.set(true)
        }
        return fallbackKeyForWrap(fallbackAlias, authRequired)
    }

    private class GenResult(
        val key: SecretKey?,
        val timedOut: Boolean,
        val error: Throwable?
    )

    /**
     * توليد على خيط منفصل بسقف زمني: خيط توليد عالق داخل
     * Keystore لا يمكن قتله، لكنه لا يحبس المستدعي ولا بقية
     * العمليات، واكتماله المتأخر آمن بفضل فصل الأسماء أعلاه.
     */
    private fun generateWithWatchdog(
        alias: String,
        authRequired: Boolean,
        strongBox: Boolean
    ): GenResult {
        val future = genInFlight.computeIfAbsent(alias) {
            pool.submit<SecretKey?> {
                try {
                    generateKey(alias, authRequired, strongBox)
                } finally {
                    genInFlight.remove(alias)
                }
            }
        }
        return try {
            val key = future.get(GEN_TIMEOUT_MS, TimeUnit.MILLISECONDS)
            if (key != null) {
                GenResult(key, timedOut = false, error = null)
            } else {
                GenResult(
                    null, timedOut = false,
                    error = IllegalStateException(
                        "Keystore key generation failed: $alias"
                    )
                )
            }
        } catch (e: TimeoutException) {
            future.cancel(false)
            GenResult(null, timedOut = true, error = null)
        } catch (e: ExecutionException) {
            GenResult(null, timedOut = false, error = e.cause ?: e)
        } catch (e: InterruptedException) {
            Thread.currentThread().interrupt()
            GenResult(null, timedOut = true, error = null)
        }
    }

    private class WatchResult<T>(
        val value: T?,
        val timedOut: Boolean,
        val error: Throwable?
    )

    /**
     * عملية Keystore صغيرة بحارس زمني: خيط عالق داخل StrongBox
     * لا يمكن قتله، لكنه لا يحبس المستدعي عن تجربة الاحتياطي.
     */
    private fun <T> withWatchdog(
        timeoutMs: Long = OP_TIMEOUT_MS,
        block: () -> T
    ): WatchResult<T> {
        val future = pool.submit<T> { block() }
        return try {
            WatchResult(
                future.get(timeoutMs, TimeUnit.MILLISECONDS),
                timedOut = false, error = null
            )
        } catch (e: TimeoutException) {
            future.cancel(false)
            WatchResult(null, timedOut = true, error = null)
        } catch (e: ExecutionException) {
            WatchResult(null, timedOut = false, error = e.cause ?: e)
        } catch (e: InterruptedException) {
            Thread.currentThread().interrupt()
            WatchResult(null, timedOut = true, error = null)
        }
    }

    /**
     * يعيد null عند تعذر StrongBox بأي صورة، فيُعاد التوليد
     * بدونه بالاسم الاحتياطي (TEE/برمجي بنفس شروط المصادقة):
     * بعض الأجهزة ترمي استثناءات غير ProviderException عند
     * تركيبة StrongBox مع unlockedDeviceRequired/مصادقة لكل
     * عملية. مفتاح Keystore بلا StrongBox أقوى بكثير من الرجوع
     * لحزمة PIN وحدها، ولم يُلفّ أي سرّ بعد عند هذه النقطة.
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
     * فك pepper بأي مفتاح جهاز موجود (رئيسي/احتياطي): pepper
     * ملفوف بالاحتياطي يبقى قابلًا للفك حتى لو اكتمل توليد
     * StrongBox متأخر وظهر المفتاح الرئيسي بعده. لا توليد هنا
     * أبدًا؛ غياب المفتاحين خطأ صريح والبيانات لا تُمسّ.
     */
    /**
     * لفّ pepper بحارس زمني: تعليق المفتاح الرئيسي يجرّب
     * الاحتياطي ويتجاوز الرئيسي بعدها في هذه العملية.
     */
    private fun wrapPepper(pepper: ByteArray): String {
        val (alias, key) = deviceKeyForWrap()
        val first = withWatchdog { encrypt(key, pepper) }
        first.value?.let { return it }
        // أي خطأ تشفير بالرئيسي (لا المهلة فقط) يجرّب الاحتياطي:
        // لم يُلفّ سرّ بعد، فلا مخاطرة فقد. إن كان اللف بالاحتياطي
        // أصلًا فالخطأ نهائي.
        if (!first.timedOut && alias != DEVICE_ALIAS) {
            throw first.error
                ?: IllegalStateException("Vault pepper wrap failed")
        }
        if (alias != DEVICE_ALIAS) {
            throw KeystoreBusyException("Vault pepper wrap timed out")
        }
        val fallback = fallbackKeyForWrap(DEVICE_ALIAS_FALLBACK, false)
        val second = withWatchdog { encrypt(fallback.second, pepper) }
        second.value?.let {
            deviceMainBroken.set(true)
            return it
        }
        if (second.timedOut) {
            throw KeystoreBusyException("Vault pepper wrap timed out")
        }
        throw second.error
            ?: IllegalStateException("Vault pepper wrap failed")
    }

    private fun unwrapPepper(wrapped: ByteArray): ByteArray {
        var lastError: Throwable? = null
        var anyTimedOut = false
        var mainTimedOut = false
        val aliases = if (deviceMainBroken.get()) {
            listOf(DEVICE_ALIAS_FALLBACK, DEVICE_ALIAS)
        } else {
            listOf(DEVICE_ALIAS, DEVICE_ALIAS_FALLBACK)
        }
        for (alias in aliases) {
            val lookup = withWatchdog(UNWRAP_TIMEOUT_MS) {
                existingKey(alias)
            }
            if (lookup.timedOut) {
                anyTimedOut = true
                if (alias == DEVICE_ALIAS) mainTimedOut = true
                continue
            }
            val key = lookup.value ?: continue
            val result = withWatchdog(UNWRAP_TIMEOUT_MS) {
                decrypt(key, wrapped)
            }
            result.value?.let {
                if (mainTimedOut) deviceMainBroken.set(true)
                return it
            }
            if (result.timedOut) {
                anyTimedOut = true
                if (alias == DEVICE_ALIAS) mainTimedOut = true
            } else {
                lastError = result.error
            }
        }
        if (anyTimedOut && lastError == null) {
            // تعليق لا فقدان مفتاح: مهلة قابلة للمحاولة في Dart،
            // لا «رقم غلط» ولا بناء فوق الظرف القائم.
            throw KeystoreBusyException("Vault pepper unwrap timed out")
        }
        if (lastError is KeyPermanentlyInvalidatedException) {
            throw lastError
        }
        throw lastError
            ?: KeystoreMissingException("Vault device key is missing")
    }

    /**
     * لفّ DEK للبصمة. مفتاح مُبطَل بتسجيل بصمة جديدة يُحذف ويُعاد
     * توليده هنا بأمان: DEK حاضر صريحًا في العملية بعد فتح PIN،
     * والملفوف القديم قابل للاستبدال. مفتاح الجهاز لا يُعامل هكذا
     * أبدًا لأن ظرف v3 القائم يعتمد عليه.
     */
    private fun wrapDek(dek: ByteArray): String {
        // مفتاح مُبطَل فعلًا (بصمة جديدة): يُحذف اسم البصمة
        // وحده ويُعاد توليده بنفس شروط القوة ثم يُعاد اللفّ.
        // أما طلب المصادقة حتى للتشفير فليس إبطالًا ولا حذف
        // بسببه (الحارس أسفل)؛ مفتاح الجهاز لا يُمسّ أبدًا.
        fun freshWrap(alias: String): String {
            withWatchdog {
                val ks = keyStore()
                if (ks.containsAlias(alias)) ks.deleteEntry(alias)
                true
            }
            val retryKey = if (alias == BIO_ALIAS) {
                bioKeyForWrap()
            } else {
                fallbackKeyForWrap(BIO_ALIAS_FALLBACK, true)
            }
            val retry = withWatchdog { encrypt(retryKey.second, dek) }
            retry.value?.let { return "${retryKey.first}:$it" }
            if (retry.timedOut) {
                throw KeystoreBusyException("Vault biometric wrap timed out")
            }
            // المفتاح الجديد نفسه يطلب مصادقة للتشفير: لا حل
            // بلا موجّه، وخطأ صريح بدل حلقة حذف/توليد.
            throw retry.error
                ?: IllegalStateException("Vault biometric wrap failed")
        }
        // UserNotAuthenticated ليست مفتاحًا تالفًا: أجهزة كثيرة
        // تشترط المصادقة لعملية التشفير نفسها، فاللفّ الصامت
        // يفشل بها والمفتاح سليم. حذف المفتاح هنا كان يدمّر
        // ملفوفًا قائمًا صالحًا ويكسر البصمة نهائيًا؛ الحل لفّ
        // بموجّه عند التفعيل (wrapDekBiometric) لا حذف.
        fun isStaleKey(error: Throwable?): Boolean =
            error is KeyPermanentlyInvalidatedException ||
                error is InvalidKeyException

        val (alias, key) = bioKeyForWrap()
        val first = withWatchdog { encrypt(key, dek) }
        first.value?.let { return "$alias:$it" }
        if (first.error is UserNotAuthenticatedException) {
            throw first.error
        }
        if (isStaleKey(first.error)) return freshWrap(alias)
        if (!first.timedOut && alias != BIO_ALIAS) {
            throw first.error
                ?: IllegalStateException("Vault biometric wrap failed")
        }
        if (alias != BIO_ALIAS) {
            throw KeystoreBusyException("Vault biometric wrap timed out")
        }
        val fallback = fallbackKeyForWrap(BIO_ALIAS_FALLBACK, true)
        val second = withWatchdog { encrypt(fallback.second, dek) }
        second.value?.let {
            bioMainBroken.set(true)
            return "${fallback.first}:$it"
        }
        if (isStaleKey(second.error)) {
            bioMainBroken.set(true)
            return freshWrap(fallback.first)
        }
        if (second.timedOut) {
            throw KeystoreBusyException("Vault biometric wrap timed out")
        }
        throw second.error
            ?: IllegalStateException("Vault biometric wrap failed")
    }


    /**
     * لفّ DEK بموجّه بصمة مربوط بعملية التشفير نفسها
     * (CryptoObject): أجهزة تشترط المصادقة لكل عملية بما فيها
     * التشفير، فاللفّ الصامت عند التفعيل يفشل دائمًا عليها
     * رغم سلامة المفتاح والبصمة. التفعيل فعل مستخدم حاضر
     * والخزنة مفتوحة، فالموجّه هنا هو المسار الصحيح، وبلا
     * أي تخفيض: بصمة قوية لكل عملية كما هو.
     */
    private fun wrapDekBiometric(
        activity: FragmentActivity,
        dataB64: String?,
        title: String,
        subtitle: String,
        negative: String,
        result: MethodChannel.Result
    ) {
        if (title.isBlank() || negative.isBlank()) {
            mainHandler.post {
                result.error("biometric_invalid_prompt", "Blank prompt text", null)
            }
            return
        }
        if (promptInFlight.get() &&
            System.currentTimeMillis() - promptSinceMs > PROMPT_STALE_MS
        ) {
            promptInFlight.set(false)
        }
        if (!promptInFlight.compareAndSet(false, true)) {
            mainHandler.post {
                result.error("biometric_busy", "Biometric prompt already showing", null)
            }
            return
        }
        promptSinceMs = System.currentTimeMillis()
        val answered = AtomicBoolean(false)
        var lockHeld = false
        fun answerOnce(action: (MethodChannel.Result) -> Unit) {
            if (answered.compareAndSet(false, true)) {
                promptInFlight.set(false)
                if (lockHeld) {
                    lockHeld = false
                    bioLock.unlock()
                }
                mainHandler.post { action(result) }
            }
        }
        pool.execute {
            val dek: ByteArray
            val cipher: Cipher
            val alias: String
            try {
                dek = decodeArg(dataB64)
                lockHeld = bioLock.tryLock(LOCK_WAIT_MS, TimeUnit.MILLISECONDS)
                if (!lockHeld) {
                    throw KeystoreBusyException("Vault biometric wrap busy")
                }
                fun initCipher(): Pair<String, Cipher> {
                    val (a, key) = bioKeyForWrap()
                    val c = Cipher.getInstance(TRANSFORMATION)
                    c.init(Cipher.ENCRYPT_MODE, key)
                    return a to c
                }
                val prepared = try {
                    withWatchdog { initCipher() }
                } catch (e: Exception) {
                    WatchResult(null, timedOut = false, error = e)
                }
                val pair = prepared.value ?: run {
                    if (prepared.timedOut) {
                        throw KeystoreBusyException(
                            "Vault biometric wrap timed out"
                        )
                    }
                    val error = prepared.error
                    if (error !is KeyPermanentlyInvalidatedException &&
                        error !is InvalidKeyException
                    ) {
                        throw error
                            ?: IllegalStateException(
                                "Vault biometric wrap failed"
                            )
                    }
                    // مفتاح مُبطَل بتسجيل بصمة جديدة: حذف اسمه
                    // وحده وإعادة توليد بنفس القوة ثم تهيئة جديدة.
                    withWatchdog {
                        val ks = keyStore()
                        for (a in listOf(BIO_ALIAS, BIO_ALIAS_FALLBACK)) {
                            if (ks.containsAlias(a)) ks.deleteEntry(a)
                        }
                        true
                    }
                    val retry = withWatchdog { initCipher() }
                    retry.value ?: throw retry.error
                        ?: IllegalStateException(
                            "Vault biometric wrap failed"
                        )
                }
                alias = pair.first
                cipher = pair.second
                require(cipher.iv.size == IV_LEN) {
                    "Unexpected GCM IV length"
                }
            } catch (e: KeystoreBusyException) {
                answerOnce { it.error("keystore_busy", e.message, null) }
                return@execute
            } catch (e: Exception) {
                answerOnce { it.error("keystore_failed", e.message, null) }
                return@execute
            }
            val iv = cipher.iv
            // القفل لتهيئة المفتاح فقط ويُفك على خيطه نفسه قبل
            // الموجّه: فكّه من خيط ردّ آخر يرمي استثناء قفل.
            if (lockHeld) {
                lockHeld = false
                bioLock.unlock()
            }
            mainHandler.post {
                if (BiometricManager.from(activity).canAuthenticate(
                        BiometricManager.Authenticators.BIOMETRIC_STRONG
                    ) != BiometricManager.BIOMETRIC_SUCCESS
                ) {
                    answerOnce {
                        it.error(
                            "biometric_unavailable",
                            "No strong biometric enrolled", null
                        )
                    }
                    return@post
                }
                if (activity.isFinishing || activity.isDestroyed) {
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
                                pool.execute {
                                    try {
                                        val authedCipher =
                                            authResult.cryptoObject?.cipher
                                                ?: throw IllegalStateException(
                                                    "Missing CryptoObject cipher"
                                                )
                                        val wrapped = withWatchdog {
                                            iv + authedCipher.doFinal(dek)
                                        }
                                        val bytes = wrapped.value
                                        if (bytes == null) {
                                            answerOnce {
                                                if (wrapped.timedOut) {
                                                    it.error(
                                                        "keystore_busy",
                                                        "Biometric wrap timed out",
                                                        null
                                                    )
                                                } else {
                                                    it.error(
                                                        "keystore_failed",
                                                        wrapped.error?.message,
                                                        null
                                                    )
                                                }
                                            }
                                            return@execute
                                        }
                                        answerOnce {
                                            it.success(
                                                "$alias:" +
                                                    Base64.encodeToString(
                                                        bytes, Base64.NO_WRAP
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
                    answerOnce { it.error("biometric_failed", e.message, null) }
                }
            }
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
        // علم عالق من موجّه ضاع ردّه يُهجر بعد السقف، فلا يموت
        // ظهور البصمة لبقية عمر العملية.
        if (promptInFlight.get() &&
            System.currentTimeMillis() - promptSinceMs > PROMPT_STALE_MS
        ) {
            promptInFlight.set(false)
        }
        if (!promptInFlight.compareAndSet(false, true)) {
            mainHandler.post {
                result.error("biometric_busy", "Biometric prompt already showing", null)
            }
            return
        }
        promptSinceMs = System.currentTimeMillis()
        val answered = AtomicBoolean(false)
        fun answerOnce(action: (MethodChannel.Result) -> Unit) {
            if (answered.compareAndSet(false, true)) {
                promptInFlight.set(false)
                mainHandler.post { action(result) }
            }
        }
        // تهيئة Cipher بمفتاح مشروط بالبصمة عملية Keystore بطيئة
        // (StrongBox): خلفيًا، لا على خيط الواجهة، وبلا قفل عائلة:
        // قراءة/تهيئة لا تولّد، وحبسها خلف لفّ عالق يعلّق الفتح.
        pool.execute {
            val wrapped: ByteArray
            val cipher: Cipher
            // صيغة جديدة "alias:base64": تهيئة GCM تنجح بأي مفتاح
            // فلا تخمين. القديمة بلا اسم تُجرَّب كما كانت.
            val taggedAlias = dataB64?.substringBefore(':', "")
                ?.takeIf { it == BIO_ALIAS || it == BIO_ALIAS_FALLBACK }
            try {
                wrapped = decodeArg(
                    if (taggedAlias != null) {
                        dataB64!!.substringAfter(':')
                    } else dataB64
                )
                // أي مفتاح بصمة موجود (رئيسي/احتياطي)، بلا توليد:
                // غيابهما يعني ملفوفًا لا مفتاح له، وPIN هو المسار.
                var found: Cipher? = null
                var lastError: Throwable? = null
                var anyTimedOut = false
                var mainTimedOut = false
                val aliases = if (taggedAlias != null) {
                    listOf(taggedAlias)
                } else if (bioMainBroken.get()) {
                    listOf(BIO_ALIAS_FALLBACK, BIO_ALIAS)
                } else {
                    listOf(BIO_ALIAS, BIO_ALIAS_FALLBACK)
                }
                for (alias in aliases) {
                    val lookup = existingKeyWatchdog(alias)
                    if (lookup.timedOut) {
                        anyTimedOut = true
                        if (alias == BIO_ALIAS) mainTimedOut = true
                        continue
                    }
                    val key = lookup.value ?: continue
                    val result = withWatchdog { decryptCipher(key, wrapped) }
                    if (result.value != null) {
                        found = result.value
                        if (mainTimedOut) bioMainBroken.set(true)
                        break
                    }
                    if (result.timedOut) {
                        anyTimedOut = true
                        if (alias == BIO_ALIAS) mainTimedOut = true
                    } else {
                        lastError = result.error
                    }
                }
                if (found == null && anyTimedOut && lastError == null) {
                    throw KeystoreBusyException(
                        "Vault biometric cipher timed out"
                    )
                }
                cipher = found ?: throw lastError
                    ?: IllegalStateException("Vault biometric key is missing")
            } catch (e: KeystoreBusyException) {
                answerOnce { it.error("keystore_busy", e.message, null) }
                return@execute
            } catch (e: KeyPermanentlyInvalidatedException) {
                answerOnce { it.error("key_invalidated", e.message, null) }
                return@execute
            } catch (e: Exception) {
                answerOnce { it.error("keystore_failed", e.message, null) }
                return@execute
            }
            mainHandler.post {
                // لا بصمة قوية مسجّلة: خطأ صريح فوري بدل موجّه
                // لا يظهر وصمت يبدو تعليقًا.
                if (BiometricManager.from(activity).canAuthenticate(
                        BiometricManager.Authenticators.BIOMETRIC_STRONG
                    ) != BiometricManager.BIOMETRIC_SUCCESS
                ) {
                    answerOnce {
                        it.error(
                            "biometric_unavailable",
                            "No strong biometric enrolled", null
                        )
                    }
                    return@post
                }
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
                                pool.execute {
                                    try {
                                        val authedCipher =
                                            authResult.cryptoObject?.cipher
                                                ?: throw IllegalStateException(
                                                    "Missing CryptoObject cipher"
                                                )
                                        val result = withWatchdog {
                                            authedCipher.doFinal(
                                                wrapped.copyOfRange(
                                                    IV_LEN, wrapped.size
                                                )
                                            )
                                        }
                                        val dek = result.value
                                        if (dek == null) {
                                            answerOnce {
                                                if (result.timedOut) {
                                                    it.error(
                                                        "keystore_busy",
                                                        "Biometric unwrap timed out",
                                                        null
                                                    )
                                                } else {
                                                    it.error(
                                                        "keystore_failed",
                                                        result.error?.message,
                                                        null
                                                    )
                                                }
                                            }
                                            return@execute
                                        }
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

    /**
     * PBKDF2-HMAC-SHA256 أصليًا: نفس خوارزمية Dart وتكراراتها
     * وملحها وطول مفتاحها (256 بت) وناتجها بايتًا ببايت، لكن
     * بتنفيذ النظام المسرَّع. النقي في Dart كان 30-60 ثانية
     * لفتح صحيح واحد. الرقم آسكي بعد تطبيع Dart فترميز
     * PBEKeySpec لا غموض فيه. حدود صارمة: لا تكرارات خارج
     * ما تقبله الأظرف أصلًا.
     */
    private fun derivePinKey(
        pin: String?,
        saltB64: String?,
        iterations: Int?
    ): String {
        require(!pin.isNullOrEmpty() && pin.length <= 64) { "Bad pin" }
        require(iterations != null && iterations in 1..1000000) {
            "Bad iterations"
        }
        val salt = decodeArg(saltB64)
        require(salt.size in 8..64) { "Bad salt" }
        val spec = PBEKeySpec(pin.toCharArray(), salt, iterations, 256)
        try {
            val key = SecretKeyFactory
                .getInstance("PBKDF2WithHmacSHA256")
                .generateSecret(spec)
                .encoded
            require(key != null && key.size == 32) { "Bad derived key" }
            return Base64.encodeToString(key, Base64.NO_WRAP)
        } finally {
            spec.clearPassword()
        }
    }

    /**
     * هل توجد بصمة قوية مسجّلة فعلًا؟ تفعيل البصمة كان ينجح
     * باللفّ وحده حتى بلا بصمة مسجّلة، ثم الموجّه لا يظهر
     * أبدًا عند الدخول التالي. الحالة تُفحص عند التفعيل وقبل
     * الموجّه، والمفتاح المشروط يبقى قويًا فقط بلا تخفيض.
     */
    private fun biometricStatus(): String {
        val activity = activityRef ?: return "unavailable"
        // سياق التطبيق لا النشاط: نشاط يُعاد إنشاؤه/ينتهي كان
        // يعيد «unavailable» غامضة ترفض تفعيلًا سليمًا.
        return when (
            BiometricManager.from(activity.applicationContext)
                .canAuthenticate(
                BiometricManager.Authenticators.BIOMETRIC_STRONG
            )
        ) {
            BiometricManager.BIOMETRIC_SUCCESS -> "success"
            BiometricManager.BIOMETRIC_ERROR_NONE_ENROLLED ->
                "none_enrolled"
            BiometricManager.BIOMETRIC_ERROR_NO_HARDWARE ->
                "no_hardware"
            BiometricManager.BIOMETRIC_ERROR_HW_UNAVAILABLE ->
                "hw_unavailable"
            BiometricManager.BIOMETRIC_ERROR_SECURITY_UPDATE_REQUIRED ->
                "security_update_required"
            else -> "unavailable"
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
