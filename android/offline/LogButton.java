package offline;

import android.app.Activity;
import android.app.AlertDialog;
import android.app.Application;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.DialogInterface;
import android.graphics.Typeface;
import android.os.Bundle;
import android.util.Log;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import java.io.File;

/** A small LOG button over the game: tap shows the log, long press hides the button. Away while an Arena fight is on. */
final class LogButton implements Application.ActivityLifecycleCallbacks, View.OnClickListener,
        View.OnLongClickListener {
    private static final int COPY_LIMIT = 150000;
    private final File modLog;
    /** There while Pace.lua runs an Arena fight. */
    private final File arena;
    private boolean hidden;

    private LogButton(File modLog) {
        this.modLog = modLog;
        arena = new File(modLog.getParentFile(), "offline_arena");
        arena.delete(); // left behind when the game was closed in the middle of a fight
    }

    static void attach(Application app, File modLog) {
        app.registerActivityLifecycleCallbacks(new LogButton(modLog));
    }

    @Override public void onActivityResumed(Activity activity) {
        try {
            ViewGroup decor = (ViewGroup) activity.getWindow().getDecorView();
            if (decor.findViewWithTag("offline-log") != null) return;
            final Button button = new Button(activity);
            button.setTag("offline-log");
            button.setText("LOG");
            button.setTextSize(10);
            button.setAlpha(0.6f);
            button.setOnClickListener(this);
            button.setOnLongClickListener(this);
            float dp = activity.getResources().getDisplayMetrics().density;
            FrameLayout.LayoutParams at = new FrameLayout.LayoutParams((int) (56 * dp), (int) (38 * dp),
                    Gravity.LEFT | Gravity.CENTER_VERTICAL);
            decor.addView(button, at);
            hidden = false;
            button.post(new Runnable() {
                @Override public void run() {
                    button.setVisibility(hidden || arena.exists() ? View.GONE : View.VISIBLE);
                    button.postDelayed(this, 500);
                }
            });
        } catch (Throwable e) {
            Log.e("PlagueOffline", "no log button", e);
        }
    }

    @Override public boolean onLongClick(View view) {
        hidden = true;
        view.setVisibility(View.GONE);
        return true;
    }

    @Override public void onClick(View view) {
        final Activity activity = (Activity) view.getContext();
        new Thread("offline-show-log") {
            @Override public void run() {
                String text;
                try {
                    text = new String(ModInstaller.collect(modLog), "UTF-8");
                } catch (Throwable e) {
                    text = "log error: " + e;
                }
                final String all = text;
                activity.runOnUiThread(new Runnable() {
                    @Override public void run() {
                        if (activity.isFinishing()) return;
                        try {
                            show(activity, all);
                        } catch (android.view.WindowManager.BadTokenException closed) {
                            // the screen went away while the log was being collected
                        }
                    }
                });
            }
        }.start();
    }

    private static void show(final Activity activity, final String all) {
        TextView view = new TextView(activity);
        view.setTypeface(Typeface.MONOSPACE);
        view.setTextSize(9);
        view.setPadding(20, 20, 20, 20);
        view.setText(all.length() > 30000
                ? "(awal log dipotong)\n" + all.substring(all.length() - 30000) : all);
        ScrollView scroll = new ScrollView(activity);
        scroll.addView(view);
        new AlertDialog.Builder(activity).setTitle("Log mod offline").setView(scroll)
                .setNegativeButton("Tutup", null)
                .setPositiveButton("Salin semua", new DialogInterface.OnClickListener() {
                    @Override public void onClick(DialogInterface dialog, int which) {
                        ClipboardManager clip =
                                (ClipboardManager) activity.getSystemService(Context.CLIPBOARD_SERVICE);
                        String clipText = all.length() > COPY_LIMIT
                                ? all.substring(all.length() - COPY_LIMIT) : all;
                        clip.setPrimaryClip(ClipData.newPlainText("log", clipText));
                        Toast.makeText(activity, "Log tersalin", Toast.LENGTH_SHORT).show();
                    }
                }).show();
    }

    @Override public void onActivityCreated(Activity activity, Bundle state) {}
    @Override public void onActivityStarted(Activity activity) {}
    @Override public void onActivityPaused(Activity activity) {}
    @Override public void onActivityStopped(Activity activity) {}
    @Override public void onActivitySaveInstanceState(Activity activity, Bundle state) {}
    @Override public void onActivityDestroyed(Activity activity) {}
}
