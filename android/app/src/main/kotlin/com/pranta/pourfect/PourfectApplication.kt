package com.pranta.pourfect

import android.app.Application
import android.content.Context
import android.provider.Settings
import com.google.firebase.analytics.FirebaseAnalytics
import com.google.firebase.crashlytics.FirebaseCrashlytics

/**
 * Keeps Google's test robots out of Analytics and Crashlytics.
 *
 * Every upload to Play is run by the pre-launch report on Firebase Test Lab
 * devices. Those robots open screens directly, including library screens
 * that only work when the app itself starts them: on 2026-12-21 they made
 * `ProxyBillingActivity` (Play Billing) and `HsdpShimActivity` (Play Core)
 * throw on a OnePlus 8 Pro, and with only a handful of real players
 * Crashlytics read "28% crash-free" while Play's own vitals showed no
 * player crash at all. They also showed up in Analytics as US "players".
 *
 * Test Lab marks its devices with the system setting `firebase.test.lab`.
 * This runs in Application.onCreate, before any Activity, so it also covers
 * the library screens the robots launch without MainActivity, which no Dart
 * code would reach. The Dart side asks the same question
 * (`isTestLab` on `pourfect/diagnostics`) so it doesn't switch collection
 * back on at startup.
 */
class PourfectApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        if (!isTestLab(this)) return
        try {
            FirebaseCrashlytics.getInstance().setCrashlyticsCollectionEnabled(false)
            FirebaseAnalytics.getInstance(this).setAnalyticsCollectionEnabled(false)
        } catch (error: Throwable) {
            // Firebase missing or not initialised: nothing to switch off.
        }
    }

    companion object {
        fun isTestLab(context: Context): Boolean = try {
            Settings.System.getString(context.contentResolver, "firebase.test.lab") == "true"
        } catch (error: Throwable) {
            false
        }
    }
}
