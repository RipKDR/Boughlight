package studio.boughlight.boughlight

import android.os.Build
import android.service.wallpaper.WallpaperService
import android.util.Log
import android.view.SurfaceHolder
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.embedding.engine.renderer.FlutterRenderer
import io.flutter.plugin.common.MethodChannel

class BoughWallpaper : WallpaperService() {
    // The picker and home screen can have different surfaces at the same time.
    override fun onCreateEngine(): Engine = SceneEngine()

    private inner class SceneEngine : Engine() {
        private var flutter: FlutterEngine? = null
        private var channel: MethodChannel? = null
        private var attached = false
        private var visible = false

        override fun onCreate(surfaceHolder: SurfaceHolder) {
            super.onCreate(surfaceHolder)
            setOffsetNotificationsEnabled(false)
            setTouchEventsEnabled(false)
        }

        override fun onSurfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
            super.onSurfaceChanged(holder, format, width, height)
            if (width <= 0 || height <= 0 || !holder.surface.isValid) {
                detachSurface()
                return
            }
            try {
                val engine = flutter ?: FlutterEngine(applicationContext, null, false).also {
                    flutter = it
                    channel = WallpaperData.connect(it.dartExecutor.binaryMessenger, noBackupFilesDir)
                }
                val renderer = engine.renderer
                if (!attached) {
                    renderer.startRenderingToSurface(holder.surface, false)
                    attached = true
                }
                renderer.surfaceChanged(width, height)
                // Flutter normally gets display metrics from an Activity. A picker surface
                // can be smaller than the display, so report their sizes independently.
                val display = if (Build.VERSION.SDK_INT >= 29) displayContext else null
                val screen = (display?.resources ?: resources).displayMetrics
                engine.updateDisplayMetrics(screen.widthPixels.toFloat(), screen.heightPixels.toFloat(), screen.density)
                val metrics = FlutterRenderer.ViewportMetrics()
                metrics.devicePixelRatio = screen.density
                metrics.width = width
                metrics.height = height
                metrics.minWidth = width
                metrics.maxWidth = width
                metrics.minHeight = height
                metrics.maxHeight = height
                renderer.setViewportMetrics(metrics)
                if (!engine.dartExecutor.isExecutingDart) {
                    val bundle = FlutterInjector.instance().flutterLoader().findAppBundlePath()
                    engine.dartExecutor.executeDartEntrypoint(
                        DartExecutor.DartEntrypoint(bundle, "wallpaperMain"),
                    )
                }
                updateLifecycle()
            } catch (error: RuntimeException) {
                Log.e("Boughlight", "Cannot attach wallpaper surface", error)
                releaseEngine()
            }
        }

        override fun onVisibilityChanged(visible: Boolean) {
            super.onVisibilityChanged(visible)
            this.visible = visible
            updateLifecycle()
        }

        private fun updateLifecycle() {
            val lifecycle = flutter?.lifecycleChannel ?: return
            if (visible && attached) lifecycle.appIsResumed() else lifecycle.appIsPaused()
        }

        private fun detachSurface() {
            if (!attached) return
            attached = false
            updateLifecycle()
            flutter?.renderer?.stopRenderingToSurface()
        }

        override fun onSurfaceDestroyed(holder: SurfaceHolder) {
            detachSurface()
            super.onSurfaceDestroyed(holder)
        }

        private fun releaseEngine() {
            val engine = flutter ?: return
            channel?.let(WallpaperData::disconnect)
            channel = null
            detachSurface()
            engine.lifecycleChannel.appIsDetached()
            engine.destroy()
            flutter = null
        }

        override fun onDestroy() {
            releaseEngine()
            super.onDestroy()
        }
    }
}
