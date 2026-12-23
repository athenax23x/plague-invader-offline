package offline;

import android.app.Application;
import android.content.ContentResolver;
import android.content.ContentValues;
import android.content.Context;
import android.content.SharedPreferences;
import android.net.Uri;
import android.os.Build;
import android.util.Log;

import java.io.BufferedReader;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.util.HashSet;
import java.util.Locale;
import java.util.Set;

/** Puts the offline scripts where the game looks for them, and keeps a readable log in Downloads. */
public final class ModInstaller {
    private static final String TAG = "PlagueOffline";
    private static final String SOURCE = "offline_mod/";
    private static final String TARGET = "code/luaframework/lua/";

    private ModInstaller() {}

    public static void install(Context context) {
        try {
            if (!context.getPackageName().equals(processName())) return;
            File files = context.getExternalFilesDir(null);
            if (files == null) files = context.getFilesDir();
            File modLog = new File(files, "offline_log.txt");
            LogButton.attach((Application) context.getApplicationContext(), modLog);
            int count = copyScripts(context, new File(files, TARGET));
            Log.i(TAG, "installed " + count + " scripts in " + files);
            startLog(context, modLog);
        } catch (Throwable e) {
            Log.e(TAG, "install failed", e);
        }
    }

    private static String processName() throws IOException {
        byte[] data = new byte[256];
        InputStream in = new FileInputStream("/proc/self/cmdline");
        try {
            int n = in.read(data), end = 0;
            while (end < n && data[end] != 0) end++;
            return new String(data, 0, end, "UTF-8");
        } finally {
            in.close();
        }
    }

    private static int copyScripts(Context context, File target) throws IOException {
        BufferedReader index = new BufferedReader(
                new InputStreamReader(context.getAssets().open(SOURCE + "index.txt"), "UTF-8"));
        int count = 0;
        Set<String> kept = new HashSet<String>();
        try {
            String name;
            while ((name = index.readLine()) != null) {
                if (name.length() == 0) continue;
                kept.add(name.toLowerCase(Locale.ROOT));
                File out = new File(target, name);
                File dir = out.getParentFile();
                if (!dir.isDirectory() && !dir.mkdirs()) throw new IOException("cannot create " + dir);
                InputStream in = context.getAssets().open(SOURCE + name);
                try {
                    OutputStream to = new FileOutputStream(out);
                    try {
                        copy(in, to);
                    } finally {
                        to.close();
                    }
                } finally {
                    in.close();
                }
                count++;
            }
        } finally {
            index.close();
        }
        removeOld(target, "", kept);
        return count;
    }

    /** A script that an earlier build put here and this one does not have would still replace the game's own. */
    static void removeOld(File dir, String path, Set<String> kept) {
        File[] files = dir.listFiles();
        if (files == null) return;
        for (File file : files) {
            String name = path + file.getName().toLowerCase(Locale.ROOT);
            if (file.isDirectory()) removeOld(file, name + "/", kept);
            else if (name.endsWith(".lua") && !kept.contains(name) && !file.delete()) Log.w(TAG, "kept old " + name);
        }
    }

    private static void copy(InputStream in, OutputStream out) throws IOException {
        byte[] buffer = new byte[16384];
        int n;
        while ((n = in.read(buffer)) > 0) out.write(buffer, 0, n);
    }

    /** Three files are used in turn, so the log of a crashed run survives the next two starts. */
    private static void startLog(final Context context, final File modLog) {
        if (Build.VERSION.SDK_INT < 29) return;
        final SharedPreferences prefs = context.getSharedPreferences("plague_offline", 0);
        final int slot = prefs.getInt("slot", 0) % 3 + 1;
        prefs.edit().putInt("slot", slot).commit();
        modLog.delete();
        Thread thread = new Thread("offline-log") {
            @Override public void run() {
                int wait = 5000;
                while (true) {
                    try {
                        writeLog(context, prefs, slot, modLog);
                    } catch (Throwable e) {
                        Log.e(TAG, "log failed", e);
                    }
                    try {
                        Thread.sleep(wait);
                    } catch (InterruptedException e) {
                        return;
                    }
                    if (wait < 60000) wait += 5000;
                }
            }
        };
        thread.setDaemon(true);
        thread.start();
    }

    private static void writeLog(Context context, SharedPreferences prefs, int slot, File modLog)
            throws IOException {
        // everything is collected first, so the file is open only for a moment
        byte[] text = collect(modLog);
        ContentResolver resolver = context.getContentResolver();
        String key = "log" + slot;
        String saved = prefs.getString(key, null);
        OutputStream out = null;
        if (saved != null) {
            try {
                out = resolver.openOutputStream(Uri.parse(saved), "wt");
            } catch (Exception gone) {
                out = null;
            }
        }
        if (out == null) {
            ContentValues values = new ContentValues();
            values.put("_display_name", "plague_log_" + slot + ".txt");
            values.put("mime_type", "text/plain");
            values.put("relative_path", "Download/PlagueOffline");
            Uri uri = resolver.insert(Uri.parse("content://media/external/downloads"), values);
            if (uri == null) throw new IOException("no log file");
            prefs.edit().putString(key, uri.toString()).commit();
            out = resolver.openOutputStream(uri, "wt");
        }
        try {
            out.write(text);
            out.flush();
        } finally {
            out.close();
        }
    }

    static byte[] collect(File modLog) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        out.write(("==== " + new java.util.Date() + " " + Build.MODEL + " Android "
                + Build.VERSION.RELEASE + "\n==== offline_log.txt\n").getBytes("UTF-8"));
        if (modLog.exists()) {
            InputStream in = new FileInputStream(modLog);
            try {
                copy(in, out);
            } finally {
                in.close();
            }
        } else {
            out.write("(belum ada: script mod belum jalan)\n".getBytes("UTF-8"));
        }
        out.write("\n==== logcat\n".getBytes("UTF-8"));
        out.write(logcat());
        return out.toByteArray();
    }

    /** Reads this app's own logcat, but never waits longer than three seconds for it. */
    private static byte[] logcat() {
        final ByteArrayOutputStream text = new ByteArrayOutputStream();
        java.lang.Process process = null;
        try {
            process = new ProcessBuilder("logcat", "-d", "-v", "time", "-t", "3000")
                    .redirectErrorStream(true).start();
            final java.lang.Process proc = process;
            Thread reader = new Thread("offline-logcat") {
                @Override public void run() {
                    try {
                        copy(proc.getInputStream(), text);
                    } catch (IOException stopped) {
                        // the process was ended below
                    }
                }
            };
            reader.setDaemon(true);
            reader.start();
            reader.join(3000);
        } catch (Exception e) {
            return ("logcat: " + e).getBytes();
        } finally {
            if (process != null) {
                try {
                    process.getInputStream().close();
                } catch (IOException ignored) {}
                process.destroy();
            }
        }
        return text.toByteArray();
    }
}
