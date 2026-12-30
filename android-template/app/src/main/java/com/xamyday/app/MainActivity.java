package com.xamyday.app;

import android.Manifest;
import android.app.Activity;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.ActivityNotFoundException;
import android.content.ContentValues;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Environment;
import android.provider.MediaStore;
import android.util.Base64;
import android.webkit.ValueCallback;
import android.webkit.PermissionRequest;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Toast;

import java.io.File;
import java.io.FileOutputStream;
import java.io.OutputStream;
import java.util.ArrayList;
import java.util.List;

public class MainActivity extends Activity {
    private static final String LIVE_URL = "https://xamiy1.github.io/lQmylife/life-app/";
    private static final String FALLBACK_URL = "file:///android_asset/index.html";
    private static final String CHANNEL_ID = "xamyday_alerts";
    private static final int REQ_PERMISSIONS = 100;
    private static final int REQ_FILE_CHOOSER = 101;

    private WebView webView;
    private ValueCallback<Uri[]> filePathCallback;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        webView = new WebView(this);
        WebSettings settings = webView.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setDomStorageEnabled(true);
        settings.setAllowFileAccess(true);
        settings.setAllowContentAccess(true);
        settings.setMediaPlaybackRequiresUserGesture(false);
        settings.setCacheMode(WebSettings.LOAD_DEFAULT);

        webView.addJavascriptInterface(new NativeBridge(), "XamydayNative");

        webView.setWebViewClient(new WebViewClient() {
            @Override
            public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                Uri uri = request.getUrl();
                String scheme = uri.getScheme();
                if (scheme == null) return false;
                switch (scheme) {
                    case "http":
                    case "https":
                    case "file":
                    case "about":
                    case "data":
                    case "blob":
                    case "javascript":
                        return false;
                    default:
                        openExternal(uri.toString());
                        return true;
                }
            }

            @Override
            public void onPageFinished(WebView view, String url) {
                super.onPageFinished(view, url);
                view.evaluateJavascript(BRIDGE_JS, null);
            }

            @Override
            public void onReceivedError(WebView view, WebResourceRequest request, WebResourceError error) {
                if (request.isForMainFrame()) {
                    showFallback(view);
                }
            }

            @Override
            public void onReceivedHttpError(WebView view, WebResourceRequest request, WebResourceResponse errorResponse) {
                if (request.isForMainFrame() && errorResponse.getStatusCode() >= 400) {
                    showFallback(view);
                }
            }
        });

        webView.setWebChromeClient(new WebChromeClient() {
            @Override
            public boolean onShowFileChooser(WebView view, ValueCallback<Uri[]> callback,
                                             FileChooserParams params) {
                if (filePathCallback != null) {
                    filePathCallback.onReceiveValue(null);
                }
                filePathCallback = callback;
                try {
                    startActivityForResult(params.createIntent(), REQ_FILE_CHOOSER);
                } catch (ActivityNotFoundException e) {
                    filePathCallback.onReceiveValue(null);
                    filePathCallback = null;
                    toast("لا يوجد تطبيق لاختيار الملفات");
                    return false;
                }
                return true;
            }

            @Override
            public void onPermissionRequest(PermissionRequest request) {
                // The app does not need camera or microphone access from the page.
                request.deny();
            }
        });

        webView.setDownloadListener((url, userAgent, contentDisposition, mimeType, contentLength) -> {
            if (url.startsWith("http")) {
                openExternal(url);
            }
        });

        setContentView(webView);
        requestNeededPermissions();
        webView.loadUrl(LIVE_URL);
    }

    // ---------- Permissions ----------

    private void requestNeededPermissions() {
        List<String> missing = new ArrayList<>();
        if (Build.VERSION.SDK_INT >= 33) {
            addIfMissing(missing, Manifest.permission.POST_NOTIFICATIONS);
            addIfMissing(missing, Manifest.permission.READ_MEDIA_IMAGES);
        } else {
            addIfMissing(missing, Manifest.permission.READ_EXTERNAL_STORAGE);
        }
        if (Build.VERSION.SDK_INT <= 28) {
            addIfMissing(missing, Manifest.permission.WRITE_EXTERNAL_STORAGE);
        }
        if (!missing.isEmpty()) {
            requestPermissions(missing.toArray(new String[0]), REQ_PERMISSIONS);
        }
    }

    private void addIfMissing(List<String> list, String permission) {
        if (checkSelfPermission(permission) != PackageManager.PERMISSION_GRANTED) {
            list.add(permission);
        }
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, String[] permissions, int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == REQ_PERMISSIONS) {
            notifyPermissionState();
        }
    }

    private boolean canNotify() {
        if (Build.VERSION.SDK_INT >= 33
                && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            return false;
        }
        NotificationManager nm = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
        return nm != null && nm.areNotificationsEnabled();
    }

    private void notifyPermissionState() {
        final boolean granted = canNotify();
        runOnUiThread(() -> {
            if (webView != null) {
                webView.evaluateJavascript(
                        "window.dispatchEvent(new CustomEvent('xamyday-notification-permission',{detail:"
                                + granted + "}));", null);
            }
        });
    }

    // ---------- Navigation helpers ----------

    private void showFallback(WebView view) {
        String current = view.getUrl();
        if (current == null || !current.startsWith("file:///android_asset/")) {
            view.loadUrl(FALLBACK_URL);
        }
    }

    private void openExternal(String url) {
        try {
            Intent intent;
            if (url.startsWith("intent:")) {
                intent = Intent.parseUri(url, Intent.URI_INTENT_SCHEME);
            } else {
                intent = new Intent(Intent.ACTION_VIEW, Uri.parse(url));
            }
            startActivity(intent);
        } catch (Exception e) {
            toast("تعذر فتح الرابط");
        }
    }

    private void toast(String message) {
        runOnUiThread(() -> Toast.makeText(this, message, Toast.LENGTH_LONG).show());
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == REQ_FILE_CHOOSER && filePathCallback != null) {
            Uri[] results = WebChromeClient.FileChooserParams.parseResult(resultCode, data);
            filePathCallback.onReceiveValue(results);
            filePathCallback = null;
        }
    }

    @Override
    public void onBackPressed() {
        if (webView != null && webView.canGoBack()) {
            webView.goBack();
        } else {
            super.onBackPressed();
        }
    }

    @Override
    protected void onDestroy() {
        if (webView != null) {
            webView.stopLoading();
            webView.destroy();
            webView = null;
        }
        super.onDestroy();
    }

    // ---------- Bridge exposed to the page as window.XamydayNative ----------

    public class NativeBridge {
        @android.webkit.JavascriptInterface
        public boolean canNotify() {
            return MainActivity.this.canNotify();
        }

        @android.webkit.JavascriptInterface
        public void requestNotificationPermission() {
            runOnUiThread(() -> {
                if (Build.VERSION.SDK_INT >= 33 && !canNotify()) {
                    requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, REQ_PERMISSIONS);
                } else {
                    notifyPermissionState();
                }
            });
        }

        @android.webkit.JavascriptInterface
        public boolean notify(String title, String body) {
            if (!canNotify()) return false;
            NotificationManager nm = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm == null) return false;
            if (Build.VERSION.SDK_INT >= 26) {
                NotificationChannel channel = new NotificationChannel(
                        CHANNEL_ID, "xamyday", NotificationManager.IMPORTANCE_HIGH);
                nm.createNotificationChannel(channel);
            }
            Intent launch = new Intent(MainActivity.this, MainActivity.class);
            launch.setFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP | Intent.FLAG_ACTIVITY_CLEAR_TOP);
            PendingIntent pi = PendingIntent.getActivity(MainActivity.this, 0, launch,
                    PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
            Notification.Builder builder = Build.VERSION.SDK_INT >= 26
                    ? new Notification.Builder(MainActivity.this, CHANNEL_ID)
                    : new Notification.Builder(MainActivity.this);
            builder.setSmallIcon(android.R.drawable.ic_dialog_info)
                    .setContentTitle(title == null ? "xamyday" : title)
                    .setContentText(body == null ? "" : body)
                    .setAutoCancel(true)
                    .setContentIntent(pi);
            nm.notify((int) (System.currentTimeMillis() & 0x7fffffff), builder.build());
            return true;
        }

        @android.webkit.JavascriptInterface
        public boolean saveFile(String name, String dataUrl) {
            try {
                int comma = dataUrl.indexOf(',');
                if (comma < 0) return false;
                String meta = dataUrl.substring(5, comma);
                String mime = meta.contains(";") ? meta.substring(0, meta.indexOf(';')) : meta;
                if (mime.isEmpty()) mime = "application/octet-stream";
                byte[] data = Base64.decode(dataUrl.substring(comma + 1), Base64.DEFAULT);
                String safe = (name == null ? "" : name).replaceAll("[\\\\/:*?\"<>|\\p{Cntrl}]", "_").trim();
                if (safe.isEmpty()) safe = "xamyday-file";

                if (Build.VERSION.SDK_INT >= 29) {
                    ContentValues values = new ContentValues();
                    values.put(MediaStore.Downloads.DISPLAY_NAME, safe);
                    values.put(MediaStore.Downloads.MIME_TYPE, mime);
                    values.put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS);
                    Uri uri = getContentResolver().insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values);
                    if (uri == null) return false;
                    try (OutputStream os = getContentResolver().openOutputStream(uri)) {
                        if (os == null) return false;
                        os.write(data);
                    }
                } else {
                    File dir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS);
                    if (!dir.exists()) dir.mkdirs();
                    try (FileOutputStream fos = new FileOutputStream(new File(dir, safe))) {
                        fos.write(data);
                    }
                }
                toast("تم حفظ الملف في التنزيلات: " + safe);
                return true;
            } catch (Exception e) {
                toast("تعذر حفظ الملف");
                return false;
            }
        }
    }

    // Injected into every loaded page. Routes blob/data downloads and
    // web Notifications through the native bridge; no-op outside the app.
    private static final String BRIDGE_JS =
            "(function(){"
            + "if(window.__xamydayBridge||!window.XamydayNative)return;"
            + "window.__xamydayBridge=true;"
            + "var N=window.XamydayNative;"
            + "var blobs={};"
            + "var origCreate=URL.createObjectURL;"
            + "URL.createObjectURL=function(b){var u=origCreate.call(URL,b);"
            + "try{if(b instanceof Blob)blobs[u]=b;}catch(e){}return u;};"
            + "var origClick=HTMLAnchorElement.prototype.click;"
            + "HTMLAnchorElement.prototype.click=function(){"
            + "var href=this.href||'';var name=this.getAttribute('download');"
            + "if(name!==null&&href.indexOf('blob:')===0&&blobs[href]){"
            + "var blob=blobs[href];delete blobs[href];"
            + "var fr=new FileReader();fr.onload=function(){N.saveFile(name,String(fr.result));};"
            + "fr.readAsDataURL(blob);return;}"
            + "if(name!==null&&href.indexOf('data:')===0){N.saveFile(name,href);return;}"
            + "return origClick.apply(this,arguments);};"
            + "var pending=[];"
            + "function XNotification(title,opts){opts=opts||{};"
            + "try{N.notify(String(title),String(opts.body||''));}catch(e){}"
            + "this.title=String(title);}"
            + "XNotification.permission=N.canNotify()?'granted':'default';"
            + "XNotification.requestPermission=function(cb){"
            + "return new Promise(function(res){pending.push(res);N.requestNotificationPermission();})"
            + ".then(function(p){if(typeof cb==='function')cb(p);return p;});};"
            + "window.addEventListener('xamyday-notification-permission',function(e){"
            + "XNotification.permission=e.detail?'granted':'denied';"
            + "while(pending.length)pending.shift()(XNotification.permission);});"
            + "window.Notification=XNotification;"
            + "})();";
}
