// ZenMusic · vorlon-dev

package com.zen.music.zenmusic

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.view.WindowCompat
import com.ryanheise.audioservice.AudioServiceActivity
import com.zen.music.zenmusic.addon.AddonClient
import com.zen.music.zenmusic.addon.LosslessMusicApi
import com.zen.music.zenmusic.ai.AiRemixAnalyzer
import com.zen.music.zenmusic.dsp.core.BiquadFilter
import com.zen.music.zenmusic.dsp.core.models.FilterType
import com.zen.music.zenmusic.dsp.core.models.ParametricEQ
import com.zen.music.zenmusic.dsp.core.models.ParametricEQBand
import com.zen.music.zenmusic.dsp.core.parser.ParametricEQParser
import com.zen.music.zenmusic.mirror.MirrorEngine
import com.zen.music.zenmusic.innertube.ZenInnertubeResolver
import com.zen.music.zenmusic.lossless.NativeAudioEngine
import com.zen.music.zenmusic.lossless.broadcastNativeEqualizer
import com.zen.music.zenmusic.potoken.ZenPoTokenBridge
import com.zen.music.zenmusic.liquid.ZenLiquidGlassEngine
import com.zen.music.zenmusic.liquid.ZenLiquidGlassViewFactory
import com.zen.music.zenmusic.material3.Material3Tokens
import com.zen.music.zenmusic.videoplayer.ZenVideoPlayerViewFactory
import kotlinx.coroutines.runBlocking
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import timber.log.Timber

class MainActivity : AudioServiceActivity() {
    private val mainHandler = Handler(Looper.getMainLooper())

    // Audio-device (Bluetooth) event stream state.
    private var audioDeviceEvents: EventChannel.EventSink? = null
    private var audioReceiver: BroadcastReceiver? = null

    // Volume events + audio channel state.
    private var volumeEvents: EventChannel.EventSink? = null
    private var volumeReceiver: BroadcastReceiver? = null
    private var bluetoothPermissionResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // Full-screen under the display cutout (notch) — no black
        // status-bar strip when the system bars are hidden. Flutter
        // has no API for this; it must be set natively. The window
        // extends into the cutout on ALL edges (ALWAYS on API 30+,
        // SHORT_EDGES on API 28-29; pre-28 devices have no cutout
        // reporting and need nothing).
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            WindowCompat.setDecorFitsSystemWindows(window, false)
            window.attributes.layoutInDisplayCutoutMode =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
                } else {
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
                }
        }
    }

    override fun onDestroy() {
        ZenPoTokenBridge.detachActivity(this)
        super.onDestroy()
    }

    /// Back at the root screen used to FINISH the activity and destroy the
    /// Flutter engine, so reopening the app paid a full cold start again
    /// (engine + Hive + auth + feeds). Moving the task to the background keeps
    /// everything warm: reopening is instant, and music keeps playing.
    override fun popSystemNavigator(): Boolean {
        moveTaskToBack(true)
        return true
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // REMOVED: registerExtensions(flutterEngine)

        registerAudioDeviceEvents(flutterEngine)
        registerVolumeEvents(flutterEngine)
        registerAudioChannel(flutterEngine)
        registerInnertubexChannel(flutterEngine)
        registerDspChannel(flutterEngine)
        // Diagnostics: streams the app's own logcat (all native +
        // framework lines) to the in-app log viewer.
        DiagnosticsLogCapture.register(flutterEngine)
        // Native DSP engine control (15-band EQ broadcast to all engine
        // instances — main + crossfade player).
        registerLosslessChannel(flutterEngine)
        registerAddonChannel(flutterEngine)
        // SP71: native mirror engine — the Kotlin hot-standby that resolves
        // lossless while the Dart mirror engine is resting (see
        // lib/desktop/lossless/mirror_arbiter.dart for the alternation).
        registerMirrorEngineChannel(flutterEngine)
        // SP78: offline AI remix analyzer — downloads an ONNX model (Hugging
        // Face / Essentia zoo) and runs tempo analysis fully on-device.
        registerAiRemixChannel(flutterEngine)
        // In-app APK installer channel (OTA updates)
        InstallApkPlugin.register(flutterEngine, this)
        registerLauncherLogoChannel(flutterEngine)
        // Repair any two-icons state left by older builds (alias enabled
        // while .MainActivity stayed enabled) before anything reads slots.
        reconcileLauncherIcon()
        // Native merged-stream video player (video watch page) —
        // platform-view factory; each instance owns the per-view
        // channel zen/video_player_<viewId>.
        flutterEngine.platformViewsController.registry
            .registerViewFactory(
                "zen_video_player",
                ZenVideoPlayerViewFactory(flutterEngine.dartExecutor.binaryMessenger)
            )
        ZenLiquidGlassEngine.register(flutterEngine, this)
        flutterEngine.platformViewsController.registry
            .registerViewFactory(
                ZenLiquidGlassEngine.VIEW_TYPE,
                ZenLiquidGlassViewFactory()
            )
        Material3Tokens.register(flutterEngine, this)
        // Flutter apps have no BuildConfig — use the runtime debuggable
        // flag instead. Also gates the extraction resolver's verbose logs.
        val isDebuggable =
            (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        if (isDebuggable) Timber.plant(Timber.DebugTree())
        // ZenInnertubeResolver is initialised by ZenApp on a worker thread.
        // Video token bridge: attach its WebView to this window so
        // the page actually evaluates on this device (an unattached
        // application-context WebView never ran its scripts).
        ZenPoTokenBridge.attachActivity(this)
    }


    private fun registerAudioDeviceEvents(flutterEngine: FlutterEngine) {
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "zen/audio_device")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, events: EventChannel.EventSink?) {
                    audioDeviceEvents = events
                    audioReceiver?.let {
                        try {
                            applicationContext.unregisterReceiver(it)
                        } catch (_: Exception) {
                        }
                    }
                    scheduleAudioDevicePushes()

                    val filter = IntentFilter().apply {
                        addAction(Intent.ACTION_HEADSET_PLUG)
                        addAction("android.bluetooth.adapter.action.STATE_CHANGED")
                        addAction("android.bluetooth.device.action.ACL_CONNECTED")
                        addAction("android.bluetooth.device.action.ACL_DISCONNECTED")
                        addAction("android.media.AUDIO_BECOMING_NOISY")
                    }
                    val receiver = object : BroadcastReceiver() {
                        override fun onReceive(context: Context?, intent: Intent?) {
                            scheduleAudioDevicePushes()
                        }
                    }
                    audioReceiver = receiver
                    // Android 14+ (targetSdk 34+) throws SecurityException when a
                    // context-registered receiver listens for non-protected
                    // broadcasts without an explicit export flag. These are
                    // system broadcasts, so RECEIVER_EXPORTED is required to
                    // receive them. Never let this take the app down.
                    try {
                        ContextCompat.registerReceiver(
                            applicationContext, receiver, filter,
                            ContextCompat.RECEIVER_EXPORTED,
                        )
                    } catch (t: Throwable) {
                        Log.w("ZenAudio", "audio device receiver failed", t)
                        audioReceiver = null
                    }
                }

                override fun onCancel(args: Any?) {
                    audioReceiver?.let {
                        try {
                            applicationContext.unregisterReceiver(it)
                        } catch (_: Exception) {
                        }
                    }
                    audioReceiver = null
                    audioDeviceEvents = null
                    mainHandler.removeCallbacksAndMessages(AUDIO_DEVICE_TOKEN)
                }
            })
    }

    private val AUDIO_DEVICE_TOKEN = Any()

    private fun scheduleAudioDevicePushes() {
        pushAudioDeviceName()
        mainHandler.postDelayed(
            { pushAudioDeviceName() }, AUDIO_DEVICE_TOKEN, 500L
        )
        mainHandler.postDelayed(
            { pushAudioDeviceName() }, AUDIO_DEVICE_TOKEN, 1200L
        )
    }

    private fun pushAudioDeviceName() {
        audioDeviceEvents?.success(connectedBluetoothDeviceName())
    }

    private fun connectedBluetoothDeviceName(): String? {
        val audioManager =
            getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val audioDevices =
                audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
            val activeBluetoothDevice =
                audioDevices.find { it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP }
                    ?: audioDevices.find { it.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO }
            return activeBluetoothDevice?.productName?.toString()
        }
        @Suppress("DEPRECATION")
        if (!(audioManager.isBluetoothA2dpOn || audioManager.isBluetoothScoOn)) {
            return null
        }
        return null
    }


    private fun registerInnertubexChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zen/innertubex")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "extract" -> {
                        val videoId = call.argument<String>("videoId") ?: ""
                        val maxKbps = call.argument<Int>("maxKbps") ?: 160
                        val requireM4a = call.argument<Boolean>("requireM4a") ?: false
                        val skip = (call.argument<List<String>>("skipClients") ?: emptyList()).toSet()
                        Thread {
                            try {
                                val ex = ZenInnertubeResolver.extractBlocking(
                                    videoId, maxKbps, skip, requireM4a
                                )
                                mainHandler.post {
                                    if (ex == null) {
                                        result.success(null)
                                    } else {
                                        result.success(
                                            mapOf(
                                                "videoId" to ex.videoId,
                                                "url" to ex.url,
                                                "kbps" to ex.kbps,
                                                "mimeType" to ex.mimeType,
                                                "loudnessDb" to ex.loudnessDb,
                                                "clientName" to ex.clientName,
                                                "profileId" to ex.profileId,
                                                "headers" to ex.headers,
                                            )
                                        )
                                    }
                                }
                            } catch (t: Throwable) {
                                mainHandler.post {
                                    result.error("EXTRACT_FAILED", t.message, null)
                                }
                            }
                        }.start()
                    }
                    "extractVideo" -> {
                        val videoId = call.argument<String>("videoId") ?: ""
                        val maxHeight = call.argument<Int>("maxHeight") ?: 0
                        Thread {
                            val streams = try {
                                ZenInnertubeResolver.extractVideoBlocking(
                                    videoId, maxHeight
                                )
                            } catch (t: Throwable) {
                                null
                            }
                            mainHandler.post {
                                if (streams == null) {
                                    result.success(null)
                                } else {
                                    result.success(
                                        mapOf(
                                            "videoId" to streams.videoId,
                                            "audioUrl" to streams.audioUrl,
                                            "videoUrl" to streams.videoUrl,
                                            "headers" to streams.headers,
                                            "clientName" to streams.clientName,
                                        )
                                    )
                                }
                            }
                        }.start()
                    }
                    "videoQualities" -> {
                        val videoId = call.argument<String>("videoId") ?: ""
                        Thread {
                            val list = try {
                                ZenInnertubeResolver.videoQualitiesBlocking(videoId)
                            } catch (_: Throwable) {
                                emptyList<Map<String, Any?>>()
                            }
                            mainHandler.post { result.success(list) }
                        }.start()
                    }
                    "headersFor" -> {
                        val url = call.argument<String>("url") ?: ""
                        result.success(ZenInnertubeResolver.headersFor(url))
                    }
                    "onRefused" -> {
                        val url = call.argument<String>("url") ?: ""
                        result.success(ZenInnertubeResolver.onRefused(url))
                    }
                    "onSessionChanged" -> {
                        ZenInnertubeResolver.onSessionChanged()
                        result.success(null)
                    }
                    "getVisitorData" -> {
                        Thread {
                            val vd = ZenInnertubeResolver.visitorDataBlocking()
                            mainHandler.post { result.success(vd) }
                        }.start()
                    }
                    "relatedSongs" -> {
                        val videoId = call.argument<String>("videoId") ?: ""
                        Thread {
                            val songs = try {
                                ZenInnertubeResolver.relatedSongsBlocking(videoId)
                            } catch (_: Throwable) {
                                emptyList<Map<String, Any?>>()
                            }
                            mainHandler.post { result.success(songs) }
                        }.start()
                    }
                    "channelThumb" -> {
                        val videoId = call.argument<String>("videoId") ?: ""
                        Thread {
                            val url = try {
                                ZenInnertubeResolver.channelThumbBlocking(videoId)
                            } catch (_: Throwable) {
                                null
                            }
                            mainHandler.post { result.success(url) }
                        }.start()
                    }
                    else -> result.notImplemented()
                }
            }
    }


    // Launcher icon slots. Every alias is declared android:enabled="false",
    // i.e. DISABLED by default — and PackageManager silently drops disabled
    // components from getPackageInfo(GET_ACTIVITIES) unless
    // MATCH_DISABLED_COMPONENTS is requested. The earlier enumeration
    // missed the flag, so every slot read as unavailable and the Logo page
    // was untappable. MATCH_DISABLED_COMPONENTS restores them; the
    // known-name probe below is a second net for OEM package-manager
    // quirks (direct component lookup works for disabled components).
    // Keep knownAliasNames in sync with the activity-alias list in
    // AndroidManifest.xml and LauncherLogo.catalog in launcher_logo.dart.
    private val knownLauncherAliases = listOf(
        "LogoZen1", "LogoZen2", "LogoZen3", "LogoZen4", "LogoZen5",
        "LogoZen6", "LogoZen7", "LogoZen8", "LogoZen9", "LogoZen10",
        "LogoZen11", "LogoZen12", "LogoZen13", "LogoZen14", "LogoZen15"
    )

    private fun launcherAliases(pm: PackageManager, pkg: String): List<String> {
        val found = LinkedHashSet<String>()
        try {
            val pkgInfo = pm.getPackageInfo(
                pkg,
                PackageManager.GET_ACTIVITIES
                    or PackageManager.MATCH_DISABLED_COMPONENTS)
            for (info in pkgInfo.activities ?: emptyArray()) {
                // Activity aliases carry targetActivity; plain
                // activities never do.
                if (info.targetActivity != null && info.name.startsWith(pkg)) {
                    found.add(info.name)
                }
            }
        } catch (_: Throwable) {
        }
        for (simple in knownLauncherAliases) {
            val full = "$pkg.$simple"
            try {
                pm.getActivityInfo(
                    ComponentName(pkg, full),
                    PackageManager.MATCH_DISABLED_COMPONENTS)
                found.add(full)
            } catch (_: Throwable) {
            }
        }
        return found.toList()
    }

    private fun registerLauncherLogoChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zen/launcher_logo")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "listSlots" -> {
                        try {
                            val pm = applicationContext.packageManager
                            val pkg = applicationContext.packageName
                            result.success(launcherAliases(pm, pkg))
                        } catch (_: Throwable) {
                            result.success(emptyList<String>())
                        }
                    }
                    "getCurrentSlot" -> {
                        try {
                            val pm = applicationContext.packageManager
                            val pkg = applicationContext.packageName
                            var current = "default"
                            for (name in launcherAliases(pm, pkg)) {
                                val state = pm.getComponentEnabledSetting(
                                    ComponentName(pkg, name))
                                if (state == PackageManager.COMPONENT_ENABLED_STATE_ENABLED) {
                                    current = name
                                    break
                                }
                            }
                            result.success(current)
                        } catch (_: Throwable) {
                            result.success("default")
                        }
                    }
                    "setSlot" -> {
                        val slot = call.argument<String>("slot") ?: "default"
                        try {
                            val pm = applicationContext.packageManager
                            val pkg = applicationContext.packageName
                            // Dart sends the catalog's short id ('LogoZen1');
                            // launcherAliases() returns FULL component names
                            // ('com.zen.music.zenmusic.LogoZen1'). Normalise
                            // both sides or the membership check below can
                            // never pass — that was the slot_missing red box.
                            fun full(name: String) =
                                if (name.contains('.')) name else "$pkg.$name"
                            val slotFull = if (slot == "default") "" else full(slot)
                            val aliases = launcherAliases(pm, pkg).map(::full)
                            if (slot != "default" && !aliases.contains(slotFull)) {
                                result.error(
                                    "slot_missing",
                                    "This launcher logo slot is not part of this install. Rebuild and reinstall the app once with the shipped manifest — then every slot unlocks.",
                                    null)
                                return@setMethodCallHandler
                            }
                            // Exactly ONE launcher component may stay
                            // enabled: .MainActivity (the default icon) or
                            // one of the aliases — never both. The old code
                            // enabled an alias while .MainActivity stayed
                            // enabled, so the launcher rendered TWO
                            // zenmusic icons (the duplicate-icon bug).
                            // Order matters: clear every alias, toggle
                            // .MainActivity against the pick, then enable
                            // the requested alias (none = default icon).
                            // DONT_KILL_APP keeps the running app alive; the
                            // launcher refreshes the icon on its own.
                            val mainCn = ComponentName(pkg, MainActivity::class.java.name)
                            for (name in aliases) {
                                pm.setComponentEnabledSetting(
                                    ComponentName(pkg, name),
                                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                                    PackageManager.DONT_KILL_APP)
                            }
                            if (slot == "default") {
                                // Back to the built-in icon: restore the
                                // manifest default (enabled) for the
                                // activity itself.
                                pm.setComponentEnabledSetting(
                                    mainCn,
                                    PackageManager.COMPONENT_ENABLED_STATE_DEFAULT,
                                    PackageManager.DONT_KILL_APP)
                            } else {
                                // The alias owns the icon now — the default
                                // launcher entry must go dark or the
                                // launcher shows both.
                                pm.setComponentEnabledSetting(
                                    mainCn,
                                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                                    PackageManager.DONT_KILL_APP)
                                pm.setComponentEnabledSetting(
                                    ComponentName(pkg, slotFull),
                                    PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                                    PackageManager.DONT_KILL_APP)
                            }
                            result.success(true)
                        } catch (t: Throwable) {
                            result.error("slot_error", t.message ?: "failed", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // Self-heal after an update. Older builds enabled the picked alias
    // without disabling .MainActivity, so the launcher ended up with TWO
    // zenmusic icons and that state survives app updates (component
    // enabled-state is persisted by PackageManager). Rule: exactly one
    // launcher component is enabled — an alias OR the default activity.
    // Runs once per process start and only writes state that is actually
    // inconsistent, so healthy installs see zero PackageManager churn.
    private fun reconcileLauncherIcon() {
        try {
            val pm = applicationContext.packageManager
            val pkg = applicationContext.packageName
            val mainCn = ComponentName(pkg, MainActivity::class.java.name)
            val mainState = pm.getComponentEnabledSetting(mainCn)
            // DEFAULT means "follow the manifest", which enables the
            // activity — so DEFAULT counts as usable here.
            val mainUsable =
                mainState == PackageManager.COMPONENT_ENABLED_STATE_ENABLED ||
                mainState == PackageManager.COMPONENT_ENABLED_STATE_DEFAULT
            val aliases = launcherAliases(pm, pkg)
            val enabledAlias = aliases.firstOrNull {
                pm.getComponentEnabledSetting(ComponentName(pkg, it)) ==
                    PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            }
            if (enabledAlias != null) {
                // An alias owns the icon: the default entry must be dark
                // and no other alias may stay lit.
                if (mainUsable) {
                    pm.setComponentEnabledSetting(
                        mainCn,
                        PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                        PackageManager.DONT_KILL_APP)
                }
                for (name in aliases) {
                    if (name == enabledAlias) continue
                    if (pm.getComponentEnabledSetting(ComponentName(pkg, name)) ==
                        PackageManager.COMPONENT_ENABLED_STATE_ENABLED) {
                        pm.setComponentEnabledSetting(
                            ComponentName(pkg, name),
                            PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                            PackageManager.DONT_KILL_APP)
                    }
                }
            } else if (mainState == PackageManager.COMPONENT_ENABLED_STATE_DISABLED) {
                // No alias owns the icon but the default one was switched
                // off — restore it or the app would lose its launcher entry.
                pm.setComponentEnabledSetting(
                    mainCn,
                    PackageManager.COMPONENT_ENABLED_STATE_DEFAULT,
                    PackageManager.DONT_KILL_APP)
            }
        } catch (_: Throwable) {
        }
    }


    private fun registerDspChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zen/dsp")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "available" -> result.success(true)
                    "parsePresetText" -> {
                        val text = call.argument<String>("text") ?: ""
                        Thread {
                            val eq = try {
                                ParametricEQParser.parseText(text)
                            } catch (_: Throwable) {
                                null
                            }
                            mainHandler.post {
                                result.success(eq?.let { eqToMap(it) })
                            }
                        }.start()
                    }
                    "validatePreset" -> {
                        val eq = eqFromCall(call)
                        if (eq == null) {
                            result.error("BAD_ARGS", "bands list expected", null)
                        } else {
                            result.success(ParametricEQParser.validate(eq))
                        }
                    }
                    "magnitudeResponseDb" -> {
                        val eq = eqFromCall(call)
                        if (eq == null) {
                            result.error("BAD_ARGS", "bands list expected", null)
                        } else {
                            val points = (call.argument<Any?>("points")
                                    as? Number)?.toInt()?.coerceIn(8, 512) ?: 128
                            val minHz = (call.argument<Any?>("minHz")
                                    as? Number)?.toDouble()?.coerceIn(1.0, 999.0) ?: 20.0
                            val maxHz = (call.argument<Any?>("maxHz")
                                    as? Number)?.toDouble() ?: 20000.0
                            Thread {
                                val out = magnitudeResponse(eq, points, minHz, maxHz)
                                mainHandler.post { result.success(out) }
                            }.start()
                        }
                    }
                    "responseAtFrequencies" -> {
                        val eq = eqFromCall(call)
                        val freqsRaw: List<*> =
                            call.argument("frequencies") ?: emptyList<Any?>()
                        val freqs = freqsRaw.mapNotNull { (it as? Number)?.toDouble() }
                        if (eq == null) {
                            result.error("BAD_ARGS", "bands list expected", null)
                        } else {
                            Thread {
                                val filters = activeFilters(eq)
                                val out = freqs.map { f ->
                                    dBAt(filters, eq.preamp, f)
                                }
                                mainHandler.post { result.success(out) }
                            }.start()
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun magnitudeResponse(
        eq: ParametricEQ, points: Int, minHz: Double, maxHz: Double
    ): List<Double> {
        val safeMax = if (maxHz > minHz * 2.0) maxHz else minHz * 100.0
        val filters = activeFilters(eq)
        val ratio = safeMax / minHz
        val out = ArrayList<Double>(points)
        for (i in 0 until points) {
            val t = if (points <= 1) 0.0 else i.toDouble() / (points - 1)
            val f = minHz * Math.pow(ratio, t)
            out.add(dBAt(filters, eq.preamp, f))
        }
        return out
    }

    private fun activeFilters(eq: ParametricEQ): List<BiquadFilter> =
        eq.bands.filter { it.enabled }.map {
            BiquadFilter(44100, it.frequency, it.gain, it.q, it.filterType)
        }

    private fun dBAt(filters: List<BiquadFilter>, preamp: Double, f: Double): Double {
        var mag = 1.0
        for (fl in filters) mag *= fl.magnitudeAt(f)
        val db = if (mag <= 0.0) -120.0 else 20.0 * Math.log10(mag)
        return db + preamp
    }

    private fun bandFromMap(m: Map<*, *>): ParametricEQBand {
        val ft = when ((m["filterType"] as? String)?.uppercase()) {
            "LSC" -> FilterType.LSC
            "HSC" -> FilterType.HSC
            "LPQ" -> FilterType.LPQ
            "HPQ" -> FilterType.HPQ
            else -> FilterType.PK
        }
        return ParametricEQBand(
            frequency = (m["frequency"] as? Number)?.toDouble() ?: 0.0,
            gain = (m["gain"] as? Number)?.toDouble() ?: 0.0,
            q = (m["q"] as? Number)?.toDouble() ?: 1.41,
            filterType = ft,
            enabled = (m["enabled"] as? Boolean) ?: true,
        )
    }

    private fun eqFromCall(call: MethodCall): ParametricEQ? {
        val bandsRaw: List<*> = call.argument("bands") ?: return null
        val bands = bandsRaw.mapNotNull { b ->
            (b as? Map<*, *>)?.let { bandFromMap(it) }
        }
        val preamp = (call.argument<Any?>("preamp") as? Number)?.toDouble() ?: 0.0
        return ParametricEQ(preamp = preamp, bands = bands)
    }

    private fun eqToMap(eq: ParametricEQ): Map<String, Any?> = mapOf(
        "preamp" to eq.preamp,
        "bands" to eq.bands.map { b ->
            mapOf(
                "filterType" to b.filterType.name,
                "frequency" to b.frequency,
                "gain" to b.gain,
                "q" to b.q,
                "enabled" to b.enabled,
            )
        },
        "metadata" to eq.metadata,
    )


    private fun registerAiRemixChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zen/ai_remix")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "analyze" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("BAD_ARGS", "path required", null)
                        } else {
                            val modelPath = call.argument<String>("modelPath")
                            val contract = (call.argument<Any>("contract")
                                    as? Map<String, Any?>) ?: emptyMap()
                            Thread {
                                val out = try {
                                    AiRemixAnalyzer.analyze(path, modelPath, contract)
                                } catch (t: Throwable) {
                                    mapOf("bpm" to 0.0, "source" to "dsp")
                                }
                                mainHandler.post { result.success(out) }
                            }.start()
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun registerLosslessChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zen/lossless")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "available" -> result.success(NativeAudioEngine.libraryLoaded)
                    "bandCenters" -> result.success(
                        listOf(
                            25.0, 40.0, 63.0, 100.0, 160.0,
                            250.0, 400.0, 630.0, 1000.0, 1600.0,
                            2500.0, 4000.0, 6300.0, 10000.0, 16000.0,
                        )
                    )
                    "setVocalRemoval" -> {
                        val amount = (call.argument<Number>("amount") ?: 0).toFloat()
                        com.zen.music.zenmusic.lossless.VocalRemovalState.amount =
                            amount.coerceIn(0f, 1f)
                        result.success(null)
                    }
                    "setRoomAmount" -> {
                        val amount = (call.argument<Number>("amount") ?: 0).toFloat()
                        com.zen.music.zenmusic.lossless.SpatialAudioState.room =
                            amount.coerceIn(0f, 1f)
                        result.success(null)
                    }
                    "setSpatialAudio" -> {
                        val mode = call.argument<Number>("mode")?.toInt() ?: 0
                        com.zen.music.zenmusic.lossless.SpatialAudioState.mode =
                            if (mode in listOf(6, 8, 16, 18, 100)) mode else 0
                        result.success(null)
                    }
                    "setEqualizer" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        val gainsRaw: List<*> =
                            call.argument("gains") ?: emptyList<Any?>()
                        val gains = FloatArray(NativeAudioEngine.EQUALIZER_BAND_COUNT) { i ->
                            (gainsRaw.getOrNull(i) as? Number)?.toFloat() ?: 0f
                        }
                        broadcastNativeEqualizer(enabled, gains)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }


    private val addonApi: LosslessMusicApi by lazy { LosslessMusicApi() }

    private fun registerAddonChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zen/addon")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "configure" -> {
                        addonApi.addonUrl =
                            call.argument<String>("url")?.trim()?.ifBlank { null }
                        addonApi.addonEnabled = call.argument<Boolean>("enabled") ?: false
                        result.success(null)
                    }
                    "probe" -> {
                        Thread {
                            val info = try {
                                runBlocking {
                                    addonApi.getCredentials()?.let { creds ->
                                        AddonClient(creds.baseUrl).manifest().getOrNull()?.let {
                                            mapOf("name" to it.displayName, "version" to it.version)
                                        }
                                    }
                                }
                            } catch (_: Throwable) {
                                null
                            }
                            mainHandler.post { result.success(info) }
                        }.start()
                    }
                    "resolveStream" -> {
                        val title = call.argument<String>("title") ?: ""
                        val artist = call.argument<String>("artist") ?: ""
                        val durationSec =
                            (call.argument<Any?>("durationSec") as? Number)?.toInt()
                        val album = call.argument<String>("album")
                        val quality = (call.argument<Any?>("quality") as? Number)?.toInt() ?: 27
                        Thread {
                            val stream = try {
                                if (!addonApi.isConfigured) null
                                else runBlocking {
                                    addonApi.resolveStream(
                                        title = title,
                                        artist = artist,
                                        expectedDurationSeconds = durationSec,
                                        expectedAlbum = album,
                                        preferredQuality = quality,
                                    )
                                }
                            } catch (_: Throwable) {
                                null
                            }
                            mainHandler.post {
                                if (stream == null) {
                                    result.success(null)
                                } else {
                                    result.success(
                                        mapOf(
                                            "url" to stream.url,
                                            "mimeType" to stream.mimeType,
                                            "bitDepth" to stream.bitDepth,
                                            "samplingRate" to stream.samplingRate,
                                            "formatId" to stream.formatId,
                                            "bitrateKbps" to stream.bitrateKbps,
                                            "durationSeconds" to stream.durationSeconds,
                                            "audioCodecOverride" to stream.audioCodecOverride,
                                        )
                                    )
                                }
                            }
                        }.start()
                    }
                    else -> result.notImplemented()
                }
            }
    }


    private fun registerMirrorEngineChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zen/mirror_engine")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "configure" -> {
                        val hosts = call.argument<Map<*, *>>("hosts")
                        val timeoutsRaw = call.argument<Map<*, *>>("timeouts")
                        val timeouts = HashMap<String, Int>()
                        timeoutsRaw?.forEach { (k, v) ->
                            (v as? Number)?.let { timeouts["$k"] = it.toInt() }
                        }
                        val ok = try {
                            MirrorEngine.configure(
                                tidal = hosts?.get("tidal") as? String,
                                deezer = hosts?.get("deezer") as? String,
                                qobuz = hosts?.get("qobuz") as? String,
                                apiKeyValue = (hosts?.get("apiKey") as? String) ?: "",
                                timeouts = timeouts
                            )
                        } catch (t: Throwable) {
                            Log.e("ZenMirror", "configure failed", t)
                            false
                        }
                        result.success(ok)
                    }
                    "resolve" -> {
                        val title = call.argument<String>("title") ?: ""
                        val artist = call.argument<String>("artist") ?: ""
                        val durationMs = (call.argument<Any?>("durationMs") as? Number)?.toInt()
                        val wantsHiRes = call.argument<Boolean>("wantsHiRes") ?: false
                        val budgetMs = (call.argument<Any?>("budgetMs") as? Number)?.toLong() ?: 7000L
                        Thread {
                            val reply = try {
                                MirrorEngine.resolve(title, artist, durationMs, wantsHiRes, budgetMs)
                            } catch (t: Throwable) {
                                Log.e("ZenMirror", "resolve failed", t)
                                mapOf("status" to "error", "message" to "${t.javaClass.simpleName}")
                            }
                            mainHandler.post { result.success(reply) }
                        }.start()
                    }
                    "emergency" -> {
                        val title = call.argument<String>("title") ?: ""
                        val artist = call.argument<String>("artist") ?: ""
                        val durationMs = (call.argument<Any?>("durationMs") as? Number)?.toInt()
                        val budgetMs = (call.argument<Any?>("budgetMs") as? Number)?.toLong() ?: 8000L
                        Thread {
                            val reply = try {
                                MirrorEngine.emergency(title, artist, durationMs, budgetMs)
                            } catch (t: Throwable) {
                                Log.e("ZenMirror", "emergency failed", t)
                                mapOf("status" to "error", "message" to "${t.javaClass.simpleName}")
                            }
                            mainHandler.post { result.success(reply) }
                        }.start()
                    }
                    else -> result.notImplemented()
                }
            }
    }


    private fun registerVolumeEvents(flutterEngine: FlutterEngine) {
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "zen/volume_events")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, events: EventChannel.EventSink?) {
                    volumeEvents = events
                    volumeReceiver?.let {
                        try {
                            applicationContext.unregisterReceiver(it)
                        } catch (_: Exception) {
                        }
                    }
                    pushVolume()

                    val receiver = object : BroadcastReceiver() {
                        override fun onReceive(context: Context?, intent: Intent?) {
                            val stream = intent?.getIntExtra(
                                "android.media.EXTRA_VOLUME_STREAM_TYPE", -1
                            ) ?: -1
                            if (stream == AudioManager.STREAM_MUSIC) {
                                pushVolume()
                            }
                        }
                    }
                    volumeReceiver = receiver
                    try {
                        ContextCompat.registerReceiver(
                            applicationContext, receiver,
                            IntentFilter("android.media.VOLUME_CHANGED_ACTION"),
                            ContextCompat.RECEIVER_EXPORTED,
                        )
                    } catch (t: Throwable) {
                        Log.w("ZenAudio", "volume receiver failed", t)
                        volumeReceiver = null
                    }
                }

                override fun onCancel(args: Any?) {
                    volumeReceiver?.let {
                        try {
                            applicationContext.unregisterReceiver(it)
                        } catch (_: Exception) {
                        }
                    }
                    volumeReceiver = null
                    volumeEvents = null
                }
            })
    }

    private fun pushVolume() {
        val audioManager =
            getSystemService(Context.AUDIO_SERVICE) as AudioManager
        volumeEvents?.success(
            mapOf(
                "volume" to audioManager.getStreamVolume(AudioManager.STREAM_MUSIC),
                "max" to audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC),
            )
        )
    }


    private fun registerAudioChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zen/audio")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "listDevices" -> result.success(outputDevices())
                    "getVolume" -> {
                        val audioManager =
                            getSystemService(Context.AUDIO_SERVICE) as AudioManager
                        result.success(
                            mapOf(
                                "volume" to
                                        audioManager.getStreamVolume(AudioManager.STREAM_MUSIC),
                                "max" to
                                        audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC),
                            )
                        )
                    }
                    "setVolume" -> {
                        val v = (call.arguments as? Number)?.toInt()
                        if (v == null) {
                            result.error("BAD_ARGS", "volume int expected", null)
                        } else {
                            val audioManager =
                                getSystemService(Context.AUDIO_SERVICE) as AudioManager
                            audioManager.setStreamVolume(
                                AudioManager.STREAM_MUSIC,
                                v.coerceIn(0, audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)),
                                0,
                            )
                            result.success(null)
                        }
                    }
                    "requestBluetoothPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                            ContextCompat.checkSelfPermission(
                                this, Manifest.permission.BLUETOOTH_CONNECT
                            ) != PackageManager.PERMISSION_GRANTED
                        ) {
                            bluetoothPermissionResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.BLUETOOTH_CONNECT),
                                4001,
                            )
                        } else {
                            result.success(true)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 4001) {
            bluetoothPermissionResult?.success(
                grantResults.isNotEmpty() &&
                        grantResults[0] == PackageManager.PERMISSION_GRANTED
            )
            bluetoothPermissionResult = null
        }
    }

    private fun outputDevices(): List<Map<String, Any?>> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return emptyList()
        val audioManager =
            getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val out = mutableListOf<Map<String, Any?>>()
        val hasBtPermission =
            Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                    ContextCompat.checkSelfPermission(
                        this, Manifest.permission.BLUETOOTH_CONNECT
                    ) == PackageManager.PERMISSION_GRANTED

        for (d in audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)) {
            val type = when (d.type) {
                AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
                AudioDeviceInfo.TYPE_BLUETOOTH_SCO -> "bluetooth"
                AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
                AudioDeviceInfo.TYPE_WIRED_HEADSET -> "wired"
                AudioDeviceInfo.TYPE_USB_HEADSET,
                AudioDeviceInfo.TYPE_USB_DEVICE,
                AudioDeviceInfo.TYPE_USB_ACCESSORY -> "usb"
                AudioDeviceInfo.TYPE_HDMI -> "hdmi"
                AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> "speaker"
                else -> null
            } ?: continue

            val battery =
                if (d.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP && hasBtPermission) {
                    @SuppressLint("MissingPermission")
                    val address = try {
                        d.address
                    } catch (_: Exception) {
                        null
                    }
                    btBatteryLevel(
                        d.productName?.toString(), address
                    )
                } else {
                    null
                }

            out.add(
                mapOf(
                    "name" to (d.productName?.toString() ?: "Audio device"),
                    "type" to type,
                    "battery" to battery,
                    "id" to d.id,
                )
            )
        }
        return out
    }

    private fun btBatteryLevel(name: String?, address: String?): Int? {
        return try {
            val manager =
                getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
                    ?: return null
            val adapter = manager.adapter ?: return null
            val hasPerm =
                Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                        ContextCompat.checkSelfPermission(
                            this, Manifest.permission.BLUETOOTH_CONNECT
                        ) == PackageManager.PERMISSION_GRANTED
            if (!hasPerm) return null

            val candidates: List<BluetoothDevice> = buildList {
                @SuppressLint("MissingPermission")
                if (!address.isNullOrEmpty() && address.contains(":")) {
                    try {
                        adapter.getRemoteDevice(address)?.let { add(it) }
                    } catch (_: Exception) {
                    }
                }
                @SuppressLint("MissingPermission")
                if (isEmpty() && !name.isNullOrEmpty()) {
                    adapter.bondedDevices
                        ?.filter { it.name == name }
                        ?.let { addAll(it) }
                }
            }
            if (candidates.isEmpty()) return null

            for (d in candidates) {
                @SuppressLint("MissingPermission")
                val level = try {
                    BluetoothDevice::class.java
                        .getMethod("getBatteryLevel")
                        .invoke(d) as? Int
                } catch (_: Exception) {
                    null
                }
                if (level != null && level in 1..100) return level
            }
            null
        } catch (_: Exception) {
            null
        }
    }
}
