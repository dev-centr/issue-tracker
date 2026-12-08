module issuesbrowser.updates_ui;

version (Have_dlangui):

import app_essentials;
import dlangui;
import dlangui.dialogs.dialog;
import std.conv : to;
import std.net.curl;
import std.process : browse;
import std.socket : InternetAddress, TcpSocket;
import std.string : strip;

enum string issuesBrowserVersion = strip(import("VERSION"));

AppEssentials createIssuesBrowserEssentials(Window win = null)
{
    BuildInfo info;
    info.appId = "issues-browser";
    info.appName = "Issues Browser";
    info.appVersion = issuesBrowserVersion;
    info.toolkit = "D + dlangui";
    info.repoSlug = "dev-centr/issues-browser";
    info.issuesUrl = "https://github.com/dev-centr/issues-browser/issues";
    auto mgr = new AppEssentials(info, false);
    mgr.daemonStatusProvider = () {
        try
        {
            auto s = new TcpSocket();
            scope (exit) s.close();
            s.connect(new InternetAddress("127.0.0.1", 17365));
            return "issuesd active on 127.0.0.1:17365";
        }
        catch (Exception)
        {
            return "issuesd not running (standalone)";
        }
    };
    mgr.onBeforeApplyUpdate = () {
        version (Windows)
        {
            import std.process : execute, Config;
            execute(["taskkill", "/F", "/IM", "issuesd.exe"], null, Config.suppressConsole);
        }
    };
    mgr.onRequestQuit = () {
        if (win !is null)
            win.close();
    };
    return mgr;
}

void showUpdatesDiagnosticsDialog(Window parentWindow, AppEssentials mgr)
{
    if (parentWindow is null || mgr is null)
        return;

    auto dlg = new Dialog(
        UIString.fromRaw("Settings — Updates & Diagnostics"d),
        parentWindow,
        DialogFlag.Modal | DialogFlag.Resizable,
        660,
        540
    );

    auto scroll = new ScrollWidget("ib_updates_scroll");
    scroll.layoutWidth(FILL_PARENT).layoutHeight(FILL_PARENT);
    auto col = new VerticalLayout("ib_updates_col");
    col.layoutWidth(FILL_PARENT).padding(12);

    auto snap = mgr.snapshot();

    auto h1 = new TextWidget(null, "Version & Updates"d);
    h1.fontSize(15).fontWeight(700).margins(Rect(0, 4, 0, 6));
    col.addChild(h1);

    auto verTxt = new TextWidget(
        null,
        to!dstring("v" ~ snap.currentVersion ~ "  |  build " ~ snap.buildId ~ "  |  channel: " ~ snap.installChannel)
    );
    verTxt.fontSize(11).fontWeight(600).margins(Rect(0, 0, 0, 4));
    col.addChild(verTxt);

    auto statusTxt = new TextWidget(null, to!dstring(snap.statusMessage));
    statusTxt.fontSize(10).margins(Rect(0, 0, 0, 6));
    col.addChild(statusTxt);

    if (snap.managedCommand.length)
    {
        auto cmdTxt = new TextWidget(null, to!dstring("Upgrade command: " ~ snap.managedCommand));
        cmdTxt.fontSize(10).margins(Rect(0, 0, 0, 6));
        col.addChild(cmdTxt);
    }

    auto updBtns = new HorizontalLayout();
    updBtns.margins(Rect(0, 0, 0, 8));
    auto checkBtn = new Button(null, "Check for updates"d);
    auto instBtn = new Button(null, "Install update & restart"d);
    instBtn.enabled = snap.canApply;
    checkBtn.click = delegate(Widget) {
        auto next = mgr.checkForUpdates();
        statusTxt.text = to!dstring(next.statusMessage);
        instBtn.enabled = next.canApply;
        return true;
    };
    instBtn.click = delegate(Widget) {
        auto next = mgr.installUpdate();
        statusTxt.text = to!dstring(next.statusMessage);
        return true;
    };
    updBtns.addChild(checkBtn);
    updBtns.addChild(instBtn);
    if (snap.releaseNotesUrl.length)
    {
        auto relUrl = snap.releaseNotesUrl;
        auto relBtn = new Button(null, "View release"d);
        relBtn.click = delegate(Widget) { browse(relUrl); return true; };
        updBtns.addChild(relBtn);
    }
    col.addChild(updBtns);

    auto autoCb = new CheckBox(null, "Check for updates automatically on startup"d);
    autoCb.checked = snap.autoCheckEnabled;
    autoCb.click = delegate(Widget w) {
        mgr.setAutoCheck((cast(CheckBox) w).checked);
        return true;
    };
    autoCb.margins(Rect(0, 0, 0, 12));
    col.addChild(autoCb);

    auto h2 = new TextWidget(null, "Debug Information"d);
    h2.fontSize(15).fontWeight(700).margins(Rect(0, 6, 0, 6));
    col.addChild(h2);

    auto preview = new EditBox(null, to!dstring(snap.debugReportMarkdown));
    preview.readOnly = true;
    preview.layoutWidth(FILL_PARENT).minHeight(140).maxHeight(200).margins(Rect(0, 0, 0, 8));
    col.addChild(preview);

    auto feedbackLbl = new TextWidget(null, ""d);
    feedbackLbl.fontSize(10);

    auto dbgBtns = new HorizontalLayout();
    dbgBtns.margins(Rect(0, 0, 0, 12));
    auto copyBtn = new Button(null, "Copy debug info"d);
    copyBtn.click = delegate(Widget) {
        const ok = mgr.copyDebugInfo();
        feedbackLbl.text = ok ? "Copied debug info to clipboard."d : "Clipboard copy failed."d;
        return true;
    };
    auto expBtn = new Button(null, "Export debug dump..."d);
    expBtn.click = delegate(Widget) {
        auto path = mgr.exportDebugDumpFile();
        feedbackLbl.text = to!dstring("Exported: " ~ path);
        return true;
    };
    dbgBtns.addChild(copyBtn);
    dbgBtns.addChild(expBtn);
    dbgBtns.addChild(feedbackLbl);
    col.addChild(dbgBtns);

    auto h3 = new TextWidget(null, "Application Logs"d);
    h3.fontSize(15).fontWeight(700).margins(Rect(0, 6, 0, 6));
    col.addChild(h3);

    col.addChild(new TextWidget(null, to!dstring("Active log file: " ~ snap.logFilePath)).fontSize(10));
    col.addChild(new TextWidget(null, to!dstring("Logs folder: " ~ snap.logsDir)).fontSize(10).margins(Rect(0, 0, 0, 8)));

    auto logBtns = new HorizontalLayout();
    logBtns.margins(Rect(0, 0, 0, 8));
    auto openLogBtn = new Button(null, "Open log file"d);
    openLogBtn.click = delegate(Widget) { mgr.openLogFile(); return true; };
    auto openDirBtn = new Button(null, "Open logs folder"d);
    openDirBtn.click = delegate(Widget) { mgr.openLogsFolder(); return true; };
    logBtns.addChild(openLogBtn);
    logBtns.addChild(openDirBtn);
    col.addChild(logBtns);

    auto verbCb = new CheckBox(null, "Debug logging (verbose)"d);
    verbCb.checked = snap.verboseLogging;
    verbCb.click = delegate(Widget w) {
        mgr.setVerboseLogging((cast(CheckBox) w).checked);
        return true;
    };
    col.addChild(verbCb);

    scroll.contentWidget = col;
    dlg.addChild(scroll);
    dlg.addChild(dlg.createButtonsPanel([ACTION_CLOSE], 0, 0));
    dlg.show();
}
