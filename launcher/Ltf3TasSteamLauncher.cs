using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;

namespace Ltf3TasSteamLauncher
{
    public class GfxProfile
    {
        public string Id;
        public string Label;
        public string Description;
        public string NativeGraphics;
        public string GfxParam;
        public bool ForceSoftware;

        public GfxProfile(string id, string label, string description, string nativeGraphics, string gfxParam, bool forceSoftware)
        {
            Id = id;
            Label = label;
            Description = description;
            NativeGraphics = nativeGraphics;
            GfxParam = gfxParam;
            ForceSoftware = forceSoftware;
        }

        public override string ToString()
        {
            return Label;
        }
    }

    public class LaunchResult
    {
        public int Port;
        public string Cid;
        public string Url;
        public string NativePid;
        public string LogFile;
        public string ServerMessage;
        public string ConfigDir;
        public string SavesDir;
        public string UserDataDir;
        public string SessionFile;
        public bool NativePhysics;
        public string SwfPath;
    }

    public class LauncherForm : Form
    {
        private ComboBox cmbProfile;
        private ComboBox cmbPower;
        private TextBox txtPort;
        private CheckBox chkOriginalBalance;
        private CheckBox chkNativePhysics;
        private CheckBox chkMaxBonusPreset;
        private GroupBox grpAutoRun;
        private TextBox txtSettingsFile;
        private TextBox txtPlannerFile;
        private Button btnBrowseSettings;
        private Button btnBrowsePlanner;
        private Label lblDescription;
        private Label lblStatus;
        private Button btnLaunch;
        private Button btnClose;

        public LauncherForm()
        {
            Text = "Learn to Fly 3 TAS - Steam Native Launcher";
            Width = 840;
            Height = 806;
            StartPosition = FormStartPosition.CenterScreen;
            FormBorderStyle = FormBorderStyle.FixedDialog;
            MaximizeBox = false;
            Font = new Font("Segoe UI", 9F);

            Label intro = new Label();
            intro.Left = 16;
            intro.Top = 12;
            intro.Width = 795;
            intro.Height = 74;
            intro.Text = "Runs the TAS-enabled 1.3.1 SWF inside the installed Steam native Ruffle (ruffle/ruffle_desktop.exe, the same custom wgpu fork the Steam release uses) with real Steam-style native graphics backends (Vulkan, DirectX 12, OpenGL, or DirectX 12 WARP software). " +
                "The TAS features are ported to this native process through an HTTP bridge inside the SWF: the SWF polls the local Node TAS server for commands, runs the same TAS_shop/TAS_day/TAS_rng/TAS_profile/TAS_pack/etc. handlers, and posts state/results/events back. " +
                "A separate Microsoft Edge app window opens ONLY as the TAS control panel (no browser Ruffle player); the game itself renders in the native Steam Ruffle window with exact Steam wgpu behavior.";
            Controls.Add(intro);

            Label l1 = new Label();
            l1.Left = 16; l1.Top = 100; l1.Width = 140; l1.Text = "Steam native graphics:";
            Controls.Add(l1);
            cmbProfile = new ComboBox();
            cmbProfile.Left = 164; cmbProfile.Top = 96; cmbProfile.Width = 640;
            cmbProfile.DropDownStyle = ComboBoxStyle.DropDownList;
            for (int i = 0; i < Program.Profiles.Length; i++) cmbProfile.Items.Add(Program.Profiles[i]);
            cmbProfile.SelectedIndex = 0;
            cmbProfile.SelectedIndexChanged += new EventHandler(ProfileChanged);
            Controls.Add(cmbProfile);

            Label l2 = new Label();
            l2.Left = 16; l2.Top = 138; l2.Width = 120; l2.Text = "GPU preference:";
            Controls.Add(l2);
            cmbPower = new ComboBox();
            cmbPower.Left = 164; cmbPower.Top = 134; cmbPower.Width = 250;
            cmbPower.DropDownStyle = ComboBoxStyle.DropDownList;
            cmbPower.Items.Add("Auto (Ruffle default)");
            cmbPower.Items.Add("High-performance GPU (--power high)");
            cmbPower.Items.Add("Lower-power GPU (--power low)");
            cmbPower.SelectedIndex = 0;
            Controls.Add(cmbPower);

            Label l3 = new Label();
            l3.Left = 440; l3.Top = 138; l3.Width = 95; l3.Text = "Server port:";
            Controls.Add(l3);
            txtPort = new TextBox();
            txtPort.Left = 540; txtPort.Top = 134; txtPort.Width = 80;
            txtPort.Text = "8788";
            Controls.Add(txtPort);

            chkOriginalBalance = new CheckBox();
            chkOriginalBalance.Left = 164; chkOriginalBalance.Top = 170; chkOriginalBalance.Width = 660;
            chkOriginalBalance.Text = "Original balance patch (-PoriginalBalance=1; optional, must be chosen before launch)";
            chkOriginalBalance.Checked = false;
            Controls.Add(chkOriginalBalance);

            chkNativePhysics = new CheckBox();
            chkNativePhysics.Left = 164; chkNativePhysics.Top = 196; chkNativePhysics.Width = 660;
            chkNativePhysics.Text = "Native Nape physics (use LtF3_tas_beta_nativephysics.swf + NativeNape.dll; requires native Ruffle)";
            chkNativePhysics.Checked = false;
            Controls.Add(chkNativePhysics);

            chkMaxBonusPreset = new CheckBox();
            chkMaxBonusPreset.Left = 164; chkMaxBonusPreset.Top = 222; chkMaxBonusPreset.Width = 660;
            chkMaxBonusPreset.Text = "Max bonus preset (fresh stock profile once on load; progress persists across STARTs/runs; stock-valid pack forcing allowed)";
            chkMaxBonusPreset.Checked = false;
            Controls.Add(chkMaxBonusPreset);

            lblDescription = new Label();
            lblDescription.Left = 16; lblDescription.Top = 258; lblDescription.Width = 795; lblDescription.Height = 100;
            lblDescription.BorderStyle = BorderStyle.FixedSingle;
            lblDescription.Padding = new Padding(8);
            lblDescription.BackColor = Color.FromArgb(247, 247, 247);
            Controls.Add(lblDescription);

            Label note = new Label();
            note.Left = 16; note.Top = 370; note.Width = 795; note.Height = 92;
            note.Text = "Notes: TAS saves for the native port are isolated per backend under %LOCALAPPDATA%\\LTF3TAS\\SteamNative\\Saves\\<profile> (and Ruffle config under Config\\<profile>), so TAS START/save-slot deletes do not touch your normal Steam saves. " +
                "The local Node server is started automatically if needed; if the requested port is occupied by a non-native server, the next free port is used. " +
                "The native Ruffle process is launched through cmd.exe with stdout/stderr logged to %LOCALAPPDATA%\\LTF3TAS\\SteamNative\\Logs\\native-<profile>.log; the current session (cid, port, URL, PID) is in last-session.txt. " +
                "The browser control panel's Rendering & FPS Options panel controls the browser Ruffle player only; choose the native renderer here. Browser-only canvas recording/review features (Attempt Batch video capture) are unavailable for the separate native window.";
            Controls.Add(note);

            grpAutoRun = new GroupBox();
            grpAutoRun.Left = 16; grpAutoRun.Top = 472; grpAutoRun.Width = 795; grpAutoRun.Height = 142;
            grpAutoRun.Text = "Max bonus preset auto-run import (optional: applies imported settings and starts the imported planner on game load)";
            grpAutoRun.Enabled = false;
            Controls.Add(grpAutoRun);

            Label lAutoSettings = new Label();
            lAutoSettings.Left = 12; lAutoSettings.Top = 24; lAutoSettings.Width = 98; lAutoSettings.Text = "Settings JSON:";
            grpAutoRun.Controls.Add(lAutoSettings);
            txtSettingsFile = new TextBox();
            txtSettingsFile.Left = 116; txtSettingsFile.Top = 20; txtSettingsFile.Width = 545;
            grpAutoRun.Controls.Add(txtSettingsFile);
            btnBrowseSettings = new Button();
            btnBrowseSettings.Left = 670; btnBrowseSettings.Top = 19; btnBrowseSettings.Width = 108; btnBrowseSettings.Height = 24;
            btnBrowseSettings.Text = "Browse...";
            btnBrowseSettings.Click += new EventHandler(BrowseSettingsClicked);
            grpAutoRun.Controls.Add(btnBrowseSettings);

            Label lAutoPlanner = new Label();
            lAutoPlanner.Left = 12; lAutoPlanner.Top = 58; lAutoPlanner.Width = 98; lAutoPlanner.Text = "Planner file:";
            grpAutoRun.Controls.Add(lAutoPlanner);
            txtPlannerFile = new TextBox();
            txtPlannerFile.Left = 116; txtPlannerFile.Top = 54; txtPlannerFile.Width = 545;
            grpAutoRun.Controls.Add(txtPlannerFile);
            btnBrowsePlanner = new Button();
            btnBrowsePlanner.Left = 670; btnBrowsePlanner.Top = 53; btnBrowsePlanner.Width = 108; btnBrowsePlanner.Height = 24;
            btnBrowsePlanner.Text = "Browse...";
            btnBrowsePlanner.Click += new EventHandler(BrowsePlannerClicked);
            grpAutoRun.Controls.Add(btnBrowsePlanner);

            Label lblAutoRunNote = new Label();
            lblAutoRunNote.Left = 12; lblAutoRunNote.Top = 86; lblAutoRunNote.Width = 766; lblAutoRunNote.Height = 46;
            lblAutoRunNote.Text = "Settings JSON comes from the control panel's Export Settings button (ltf3-tas-settings.json; includes current planner text). A separate planner .txt/.tasplan file overrides the settings file's planner. On launch the imported settings are applied, the beginning cutscene is skipped, fast settings are used, and the planner starts automatically (realistic START menu macro + fast speed key).";
            grpAutoRun.Controls.Add(lblAutoRunNote);
            chkMaxBonusPreset.CheckedChanged += new EventHandler(MaxBonusPresetChanged);

            lblStatus = new Label();
            lblStatus.Left = 16; lblStatus.Top = 624; lblStatus.Width = 795; lblStatus.Height = 86;
            lblStatus.BorderStyle = BorderStyle.FixedSingle;
            lblStatus.Padding = new Padding(8);
            lblStatus.Text = "Ready.";
            Controls.Add(lblStatus);

            btnLaunch = new Button();
            btnLaunch.Left = 616; btnLaunch.Top = 722; btnLaunch.Width = 96; btnLaunch.Height = 28;
            btnLaunch.Text = "Launch";
            btnLaunch.Click += new EventHandler(LaunchClicked);
            Controls.Add(btnLaunch);

            btnClose = new Button();
            btnClose.Left = 718; btnClose.Top = 722; btnClose.Width = 92; btnClose.Height = 28;
            btnClose.Text = "Close";
            btnClose.Click += new EventHandler(CloseClicked);
            Controls.Add(btnClose);

            AcceptButton = btnLaunch;
            CancelButton = btnClose;
            ProfileChanged(null, null);
            UpdateAutoRunImportUi();
        }

        private void ProfileChanged(object sender, EventArgs e)
        {
            GfxProfile p = cmbProfile.SelectedItem as GfxProfile;
            if (p != null) lblDescription.Text = p.Label + "\r\n" + p.Description;
        }

        private void MaxBonusPresetChanged(object sender, EventArgs e)
        {
            UpdateAutoRunImportUi();
        }

        private void UpdateAutoRunImportUi()
        {
            if (grpAutoRun != null) grpAutoRun.Enabled = chkMaxBonusPreset != null && chkMaxBonusPreset.Checked;
        }

        private void BrowseSettingsClicked(object sender, EventArgs e)
        {
            using (OpenFileDialog dlg = new OpenFileDialog())
            {
                dlg.Title = "Import TAS settings JSON exported from the control panel";
                dlg.Filter = "Settings JSON (*.json)|*.json|All files (*.*)|*.*";
                if (!string.IsNullOrEmpty(txtSettingsFile.Text) && File.Exists(txtSettingsFile.Text)) dlg.InitialDirectory = Path.GetDirectoryName(txtSettingsFile.Text);
                if (dlg.ShowDialog(this) == DialogResult.OK) txtSettingsFile.Text = dlg.FileName;
            }
        }

        private void BrowsePlannerClicked(object sender, EventArgs e)
        {
            using (OpenFileDialog dlg = new OpenFileDialog())
            {
                dlg.Title = "Import planner file to auto-run";
                dlg.Filter = "Planner files (*.txt;*.tasplan;*.json)|*.txt;*.tasplan;*.json|All files (*.*)|*.*";
                if (!string.IsNullOrEmpty(txtPlannerFile.Text) && File.Exists(txtPlannerFile.Text)) dlg.InitialDirectory = Path.GetDirectoryName(txtPlannerFile.Text);
                if (dlg.ShowDialog(this) == DialogResult.OK) txtPlannerFile.Text = dlg.FileName;
            }
        }

        private void LaunchClicked(object sender, EventArgs e)
        {
            GfxProfile p = cmbProfile.SelectedItem as GfxProfile;
            if (p == null) return;
            int port;
            if (!int.TryParse(txtPort.Text.Trim(), out port) || port < 1 || port > 65535)
            {
                MessageBox.Show(this, "Server port must be 1-65535.", "Invalid port", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                return;
            }
            string power = "auto";
            if (cmbPower.SelectedIndex == 1) power = "high";
            else if (cmbPower.SelectedIndex == 2) power = "low";
            string settingsPath = "", plannerPath = "";
            string settingsText = null, plannerText = null;
            if (chkMaxBonusPreset.Checked)
            {
                settingsPath = txtSettingsFile.Text.Trim().Trim('"');
                plannerPath = txtPlannerFile.Text.Trim().Trim('"');
                try
                {
                    if (!string.IsNullOrEmpty(settingsPath))
                    {
                        if (!File.Exists(settingsPath)) throw new Exception("Settings file not found: " + settingsPath);
                        settingsText = File.ReadAllText(settingsPath, Encoding.UTF8);
                        if (settingsText.Trim().Length == 0) throw new Exception("Settings file is empty: " + settingsPath);
                    }
                    if (!string.IsNullOrEmpty(plannerPath))
                    {
                        if (!File.Exists(plannerPath)) throw new Exception("Planner file not found: " + plannerPath);
                        plannerText = File.ReadAllText(plannerPath, Encoding.UTF8);
                        if (plannerText.Trim().Length == 0) throw new Exception("Planner file is empty: " + plannerPath);
                    }
                }
                catch (Exception exFile)
                {
                    lblStatus.Text = "Import failed: " + exFile.Message;
                    MessageBox.Show(this, exFile.Message, "Import failed", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                    return;
                }
            }
            btnLaunch.Enabled = false;
            lblStatus.Text = "Launching native Steam Ruffle (" + p.Label + ") ...";
            Application.DoEvents();
            try
            {
                LaunchResult r = Program.RunLaunch(p, power, port, chkOriginalBalance.Checked, chkMaxBonusPreset.Checked, chkNativePhysics.Checked, true, null, settingsText, plannerText, settingsPath, plannerPath);
                lblStatus.Text = "Launched " + p.Label + " (native wgpu) | Physics: " + (r.NativePhysics ? "Native Nape (nativephysics SWF)" : "AS3 Nape (default TAS SWF)") + "\r\nControl panel: " + r.Url + "\r\nServer: " + r.ServerMessage + "\r\nNative PID (cmd wrapper): " + r.NativePid + " | Log: " + r.LogFile + "\r\nSWF: " + r.SwfPath + "\r\nSaves: " + r.SavesDir + "\r\nSession: " + r.SessionFile;
            }
            catch (Exception ex)
            {
                Program.Log("GUI launch error: " + ex.ToString());
                lblStatus.Text = "Launch failed: " + ex.Message;
                MessageBox.Show(this, ex.Message, "Launch failed", MessageBoxButtons.OK, MessageBoxIcon.Error);
            }
            finally
            {
                btnLaunch.Enabled = true;
            }
        }

        private void CloseClicked(object sender, EventArgs e)
        {
            Close();
        }
    }

    static class Program
    {
        public static readonly GfxProfile[] Profiles = new GfxProfile[]
        {
            new GfxProfile("vulkan", "Vulkan (native Steam wgpu)",
                "Runs Steam's ruffle_desktop.exe with --graphics vulkan, selecting the real native wgpu Vulkan backend/adapter (e.g. NVIDIA GeForce RTX 3050, backend=vulkan). This is the same native rendering path the Steam launcher's Vulkan option uses for game/Penguin rendering, now driving the TAS-enabled SWF.",
                "vulkan", "steam_vulkan", false),
            new GfxProfile("dx12", "DirectX 12 (native Steam wgpu)",
                "Runs Steam's ruffle_desktop.exe with --graphics dx12, selecting the real native wgpu DirectX 12 backend (hardware adapter, e.g. NVIDIA GeForce RTX 3050, backend=dx12). This matches the Steam launcher's DirectX 12 choice rather than describing the browser WebGPU/ANGLE layer.",
                "dx12", "steam_dx12", false),
            new GfxProfile("gl", "OpenGL (native Steam wgpu)",
                "Runs Steam's ruffle_desktop.exe with --graphics gl, selecting the native OpenGL backend (e.g. NVIDIA GeForce RTX 3050/PCIe/SSE2, OpenGL 4.6). Unlike the earlier browser launcher, this is real native desktop OpenGL through the Steam Ruffle fork.",
                "gl", "steam_gl", false),
            new GfxProfile("default", "Steam default backend (native wgpu)",
                "Runs Steam's ruffle_desktop.exe with --graphics default and lets the Steam fork pick its preferred backend. On this PC its adapter probe selects Vulkan on the NVIDIA RTX 3050.",
                "default", "steam_default", false),
            new GfxProfile("dx12_warp", "DirectX 12 WARP software (native wgpu)",
                "Runs Steam's ruffle_desktop.exe with --graphics dx12 and LTF3_FORCE_SOFTWARE=1, selecting the DirectX 12 software WARP adapter (Microsoft Basic Render Driver, type Cpu). This matches Steam's DirectX 12 Software (WARP) choice; diagnostic/fallback only and much slower.",
                "dx12", "steam_dx12_warp", true)
        };

        public static string AppDataDir()
        {
            string baseDir = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            return Path.Combine(baseDir, "LTF3TAS");
        }

        public static string SteamNativeDir()
        {
            return Path.Combine(AppDataDir(), "SteamNative");
        }

        public static void Log(string msg)
        {
            try
            {
                string dir = AppDataDir();
                Directory.CreateDirectory(dir);
                File.AppendAllText(Path.Combine(dir, "steam-launcher.log"),
                    DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss.fff") + " " + msg + "\r\n", Encoding.UTF8);
            }
            catch { }
        }

        private static string NormalizeProfileId(string id)
        {
            string want = (id == null ? "" : id.Trim().ToLowerInvariant());
            if (want == "default" || want == "auto" || want == "steam-default") want = "default";
            if (want == "dx12-warp" || want == "warp" || want == "dx12_warp" || want == "software") want = "dx12_warp";
            if (want == "opengl" || want == "gl") want = "gl";
            if (want == "vulkan" || want == "vk") want = "vulkan";
            if (want == "dx12" || want == "directx12" || want == "d3d12") want = "dx12";
            return want;
        }

        private static GfxProfile FindProfile(string id)
        {
            string want = NormalizeProfileId(id);
            for (int i = 0; i < Profiles.Length; i++)
            {
                if (Profiles[i].Id == want) return Profiles[i];
            }
            return null;
        }

        private static string Q(string s)
        {
            return "\"" + s + "\"";
        }

        private static string JsonEscape(string s)
        {
            if (string.IsNullOrEmpty(s)) return "";
            StringBuilder sb = new StringBuilder(s.Length + 16);
            for (int i = 0; i < s.Length; i++)
            {
                char c = s[i];
                switch (c)
                {
                    case '\\': sb.Append("\\\\"); break;
                    case '\"': sb.Append("\\\""); break;
                    case '\r': sb.Append("\\r"); break;
                    case '\n': sb.Append("\\n"); break;
                    case '\t': sb.Append("\\t"); break;
                    default:
                        if (c < 32 || c > 126) sb.Append("\\u").Append(((int)c).ToString("x4"));
                        else sb.Append(c);
                        break;
                }
            }
            return sb.ToString();
        }

        private static string FindInPath(string exeName)
        {
            string path = Environment.GetEnvironmentVariable("PATH");
            if (string.IsNullOrEmpty(path)) return null;
            string[] parts = path.Split(Path.PathSeparator);
            for (int i = 0; i < parts.Length; i++)
            {
                try
                {
                    string p = Path.Combine(parts[i].Trim('"').Trim(), exeName);
                    if (File.Exists(p)) return p;
                }
                catch { }
            }
            return null;
        }

        private static string FindNode()
        {
            string[] candidates = new string[]
            {
                @"C:\Program Files\nodejs\node.exe",
                @"C:\Program Files (x86)\nodejs\node.exe"
            };
            for (int i = 0; i < candidates.Length; i++) if (File.Exists(candidates[i])) return candidates[i];
            return FindInPath("node.exe");
        }

        private static string FindEdge()
        {
            string[] candidates = new string[]
            {
                @"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
                @"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
                Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"Microsoft\Edge\Application\msedge.exe")
            };
            for (int i = 0; i < candidates.Length; i++) if (File.Exists(candidates[i])) return candidates[i];
            return FindInPath("msedge.exe");
        }

        private static string FindSteamRuffle(string steamDirOverride)
        {
            string dir = steamDirOverride;
            if (string.IsNullOrEmpty(dir)) dir = Environment.GetEnvironmentVariable("LTF3_STEAM_DIR");
            List<string> steamDirs = new List<string>();
            if (!string.IsNullOrEmpty(dir)) steamDirs.Add(dir);
            else
            {
                steamDirs.Add(@"C:\Program Files (x86)\Steam\steamapps\common\Learn to Fly 3");
                steamDirs.Add(@"C:\Program Files\Steam\steamapps\common\Learn to Fly 3");
            }
            for (int i = 0; i < steamDirs.Count; i++)
            {
                try
                {
                    string c = Path.Combine(steamDirs[i], @"ruffle\ruffle_desktop.exe");
                    if (File.Exists(c)) return c;
                }
                catch { }
            }
            throw new Exception("Steam native Ruffle was not found. Expected Learn to Fly 3\\ruffle\\ruffle_desktop.exe under the Steam common folder (override with --steam-dir=<Learn to Fly 3 folder> or the LTF3_STEAM_DIR environment variable).");
        }

        private static string FindRepoRoot()
        {
            string baseDir = AppDomain.CurrentDomain.BaseDirectory.TrimEnd('\\');
            List<string> candidates = new List<string>();
            candidates.Add(Path.GetFullPath(Path.Combine(baseDir, "..")));
            candidates.Add(baseDir);
            candidates.Add(Environment.CurrentDirectory);
            for (int i = 0; i < candidates.Count; i++)
            {
                try
                {
                    string c = candidates[i];
                    if (File.Exists(Path.Combine(c, "server.js")) &&
                        File.Exists(Path.Combine(c, "web\\index.html")) &&
                        File.Exists(Path.Combine(c, "swf\\LtF3_tas_beta.swf")))
                        return c;
                }
                catch { }
            }
            throw new Exception("Could not find the ltf3-tas-beta project root (server.js/web/index.html/swf/LtF3_tas_beta.swf). Keep LTF3TASSteam.exe in ltf3-tas-beta\\launcher\\ or run it from the project root.");
        }

        private static string HttpGetText(string url, int timeoutMs)
        {
            try
            {
                HttpWebRequest req = (HttpWebRequest)WebRequest.Create(url);
                req.Proxy = null;
                req.Timeout = timeoutMs;
                req.ReadWriteTimeout = timeoutMs;
                req.Method = "GET";
                using (HttpWebResponse resp = (HttpWebResponse)req.GetResponse())
                {
                    if ((int)resp.StatusCode != 200) return null;
                    using (StreamReader sr = new StreamReader(resp.GetResponseStream(), Encoding.UTF8))
                        return sr.ReadToEnd();
                }
            }
            catch { return null; }
        }

        private static bool ServerReadyNative(int port, int timeoutMs)
        {
            string health = HttpGetText("http://127.0.0.1:" + port + "/api/health", timeoutMs);
            if (string.IsNullOrEmpty(health)) return false;
            if (health.IndexOf("\"native\":true", StringComparison.OrdinalIgnoreCase) < 0) return false;
            // Require the p36+ focus capability too: a server process started
            // from an older server.js reports native:true but has no
            // /api/native/focus endpoint, which silently broke Run auto-focus.
            if (health.IndexOf("\"focus\":true", StringComparison.OrdinalIgnoreCase) < 0) return false;
            // p54 stale-server fix: require the /api/native/autorun endpoint
            // capability too. A server started before the launcher auto-run
            // import existed still reports native:true and focus:true, so it
            // was reused and then returned 404 for /api/native/autorun, which
            // made imported settings/planner files silently fail to apply.
            // Such an occupied port is treated as incompatible and the
            // launcher moves to the next free port and starts a fresh server.
            if (health.IndexOf("\"autorun\":true", StringComparison.OrdinalIgnoreCase) < 0) return false;
            // p58: launcher-started servers must also have the idle auto-exit
            // watchdog enabled ("autoExit":true in health). Older servers that
            // predate it would otherwise be reused and linger forever after
            // both the control panel and game window are closed.
            if (health.IndexOf("\"autoExit\":true", StringComparison.OrdinalIgnoreCase) < 0) return false;
            string root = HttpGetText("http://127.0.0.1:" + port + "/", timeoutMs);
            return !string.IsNullOrEmpty(root) && root.IndexOf("Learn to Fly 3 TAS", StringComparison.OrdinalIgnoreCase) >= 0;
        }

        private static bool TcpPortOpen(int port)
        {
            try
            {
                using (TcpClient client = new TcpClient())
                {
                    IAsyncResult ar = client.BeginConnect("127.0.0.1", port, null, null);
                    bool ok = ar.AsyncWaitHandle.WaitOne(250, false);
                    if (!ok) return false;
                    try { client.EndConnect(ar); } catch { return false; }
                    return client.Connected;
                }
            }
            catch { return false; }
        }

        private static void StartNodeServer(string node, string repoRoot, int port)
        {
            // Run Node from a generated hidden cmd script (ShellExecute=true) so
            // the long-lived server does not inherit/hold the launcher's stdout
            // pipe (a caller capturing launcher output returns as soon as the
            // launcher exits). Server stdout/stderr go to SteamNative\Logs.
            string logsDir = Path.Combine(SteamNativeDir(), "Logs");
            Directory.CreateDirectory(logsDir);
            string serverLog = Path.Combine(logsDir, "server-" + port + ".log");
            string serverScript = Path.Combine(logsDir, "start-server-" + port + ".cmd");
            StringBuilder sb = new StringBuilder();
            sb.AppendLine("@echo off");
            sb.AppendLine("set \"PORT=" + port + "\"");
            // p58: auto-exit watchdog (server.js) closes this server ~10 s
            // after both the control-panel SSE client and the native game
            // (poll/state/events) have been gone; 60 s startup grace if neither
            // ever connects (e.g. launch failure).
            sb.AppendLine("set \"LTF3_SERVER_AUTO_EXIT_MS=10000\"");
            sb.AppendLine("set \"LTF3_SERVER_AUTO_EXIT_STARTUP_MS=60000\"");
            sb.AppendLine("cd /d " + Q(repoRoot));
            sb.AppendLine(Q(node) + " server.js > " + Q(serverLog) + " 2>&1");
            File.WriteAllText(serverScript, sb.ToString(), Encoding.Default);
            ProcessStartInfo psi = new ProcessStartInfo();
            psi.FileName = "cmd.exe";
            psi.Arguments = "/c " + Q(serverScript);
            psi.WorkingDirectory = repoRoot;
            psi.UseShellExecute = true;
            psi.WindowStyle = ProcessWindowStyle.Hidden;
            Process p = Process.Start(psi);
            Log("Started TAS server node=" + node + " cmdPid=" + (p == null ? 0 : p.Id) + " port=" + port + " root=" + repoRoot + " serverLog=" + serverLog + " serverScript=" + serverScript);
        }

        private static int EnsureServerOnPort(string node, string repoRoot, int requestedPort, out string serverMsg)
        {
            int last = requestedPort;
            for (int port = requestedPort; port <= Math.Min(65535, requestedPort + 20); port++)
            {
                last = port;
                if (ServerReadyNative(port, 700))
                {
                    serverMsg = "reused native-capable TAS server on port " + port;
                    return port;
                }
                if (TcpPortOpen(port)) continue; // occupied by an older/non-native server or another process
                StartNodeServer(node, repoRoot, port);
                DateTime deadline = DateTime.UtcNow.AddSeconds(12);
                while (DateTime.UtcNow < deadline)
                {
                    if (ServerReadyNative(port, 500))
                    {
                        serverMsg = "started node server.js on port " + port;
                        return port;
                    }
                    Thread.Sleep(250);
                }
                // Node may have exited on startup error; try the next port.
            }
            throw new Exception("Could not start/reuse a native-capable TAS server on ports " + requestedPort + "-" + last + ". Make sure server.js is the current native-bridge version and Node.js can run " + Path.Combine(repoRoot, "server.js") + ".");
        }

        private static void StartControlPanelEdge(string edge, string url, string profileKey)
        {
            string userDataDir = Path.Combine(SteamNativeDir(), "EdgeProfiles", "steam-control-" + profileKey);
            Directory.CreateDirectory(userDataDir);
            StringBuilder a = new StringBuilder();
            a.Append("--app=\"" + url + "\" ");
            a.Append("--user-data-dir=\"" + userDataDir + "\" ");
            a.Append("--no-first-run --no-default-browser-check ");
            a.Append("--disable-background-timer-throttling --disable-renderer-backgrounding --disable-backgrounding-occluded-windows");
            ProcessStartInfo psi = new ProcessStartInfo();
            psi.FileName = edge;
            psi.Arguments = a.ToString();
            psi.UseShellExecute = true;
            Process ep = Process.Start(psi);
            Log("Opened TAS control panel Edge profile=steam-control-" + profileKey + " pid=" + (ep == null ? 0 : ep.Id) + " url=" + url + " userDataDir=" + userDataDir);
        }

        public static LaunchResult RunLaunch(GfxProfile prof, string power, int requestedPort, bool originalBalance, bool maxBonusPreset, bool nativePhysics, bool openUi, string steamDirOverride, string settingsText, string plannerText, string settingsFilePath, string plannerFilePath)
        {
            if (prof == null) throw new Exception("Unknown native graphics profile.");
            string repoRoot = FindRepoRoot();
            string node = FindNode();
            if (node == null) throw new Exception("node.exe was not found. Install Node.js or add it to PATH so the local TAS server can start.");
            string ruffleExe = FindSteamRuffle(steamDirOverride);
            string steamRoot = Path.GetFullPath(Path.Combine(Path.GetDirectoryName(ruffleExe), ".."));
            string napeDll = Path.Combine(Path.GetDirectoryName(ruffleExe), "NativeNape.dll");
            if (!File.Exists(napeDll)) throw new Exception("NativeNape.dll was not found next to ruffle_desktop.exe: " + napeDll);
            string edge = null;
            if (openUi)
            {
                edge = FindEdge();
                if (edge == null) throw new Exception("Microsoft Edge was not found. Install Edge or run with --no-ui and open the control-panel URL manually.");
            }

            string serverMsg;
            int port = EnsureServerOnPort(node, repoRoot, requestedPort, out serverMsg);
            string cid = "native" + DateTime.UtcNow.Ticks.ToString("x") + Guid.NewGuid().ToString("N").Substring(0, 6);
            string safeCid = cid.Replace("-", "");

            string baseDir = SteamNativeDir();
            string configDir = Path.Combine(baseDir, "Config", prof.Id);
            string savesDir = Path.Combine(baseDir, "Saves", prof.Id);
            string runDir = Path.Combine(baseDir, "Run");
            string logsDir = Path.Combine(baseDir, "Logs");
            Directory.CreateDirectory(configDir);
            Directory.CreateDirectory(savesDir);
            Directory.CreateDirectory(runDir);
            Directory.CreateDirectory(logsDir);
            string logFile = Path.Combine(logsDir, "native-" + prof.Id + ".log");
            string sessionFile = Path.Combine(baseDir, "last-session.txt");
            string swfName = nativePhysics ? "LtF3_tas_beta_nativephysics.swf" : "LtF3_tas_beta.swf";
            string swfPath = Path.Combine(repoRoot, @"swf\" + swfName);
            if (!File.Exists(swfPath)) throw new Exception("SWF not found: " + swfPath + (nativePhysics ? " (rebuild with tools\\build-tas-beta.ps1 to regenerate the native-physics TAS SWF)" : ""));
            string physicsMode = nativePhysics ? "native-nape" : "as3-nape";
            string bridgeUrl = "http://127.0.0.1:" + port;

            bool hasSettingsImport = !string.IsNullOrEmpty(settingsText);
            bool hasPlannerImport = !string.IsNullOrEmpty(plannerText);
            bool autoRunImport = hasSettingsImport || hasPlannerImport;
            string autoRunMetaPath = "";
            if (autoRunImport)
            {
                string settingsRawPath = Path.Combine(runDir, "autorun-" + safeCid + ".settings");
                string plannerRawPath = Path.Combine(runDir, "autorun-" + safeCid + ".planner");
                autoRunMetaPath = Path.Combine(runDir, "autorun-" + safeCid + ".json");
                UTF8Encoding utf8NoBom = new UTF8Encoding(false);
                if (hasSettingsImport) File.WriteAllText(settingsRawPath, settingsText, utf8NoBom);
                if (hasPlannerImport) File.WriteAllText(plannerRawPath, plannerText, utf8NoBom);
                string meta = "{ \"autoRun\": true, \"settings\": " + (hasSettingsImport ? "true" : "false")
                    + ", \"planner\": " + (hasPlannerImport ? "true" : "false")
                    + ", \"settingsFile\": \"" + JsonEscape(settingsFilePath == null ? "" : settingsFilePath) + "\""
                    + ", \"plannerFile\": \"" + JsonEscape(plannerFilePath == null ? "" : plannerFilePath) + "\" }";
                File.WriteAllText(autoRunMetaPath, meta, utf8NoBom);
                Log("Wrote auto-run import cid=" + safeCid + " settings=" + (hasSettingsImport ? 1 : 0) + " planner=" + (hasPlannerImport ? 1 : 0) + " meta=" + autoRunMetaPath + " settingsFile=" + (settingsFilePath == null ? "" : settingsFilePath) + " plannerFile=" + (plannerFilePath == null ? "" : plannerFilePath));
            }

            StringBuilder ra = new StringBuilder();
            ra.Append("--graphics " + prof.NativeGraphics + " ");
            if (power == "low" || power == "high") ra.Append("--power " + power + " ");
            ra.Append("--no-gui --open-url-mode allow ");
            ra.Append("--config " + Q(configDir) + " ");
            ra.Append("--save-directory " + Q(savesDir) + " ");
            ra.Append("-Pnative=1 -Pcid=" + cid + " -Pbridge=" + Q(bridgeUrl) + " ");
            if (originalBalance) ra.Append("-PoriginalBalance=1 ");
            ra.Append(Q(swfPath));

            // Launch through a generated hidden cmd script with ShellExecute=true:
            // the script sets the Steam Ruffle environment (LTF3_NAPE_DLL points
            // the fork at its native Nape physics DLL, optional WARP software flag)
            // and redirects stdout/stderr to a log file, while the detached cmd
            // wrapper does not inherit/hold the launcher's stdout pipe when the
            // launcher is called from another process that captures output.
            StringBuilder script = new StringBuilder();
            script.AppendLine("@echo off");
            script.AppendLine("set \"LTF3_NAPE_DLL=" + napeDll + "\"");
            script.AppendLine("set \"LTF3_WINDOW_TITLE=Learn to Fly 3 TAS - Native " + prof.Label + " [" + cid + "]\"");
            script.AppendLine("set \"RUST_LOG=warn,ruffle=info,avm_trace=info\"");
            if (prof.ForceSoftware) script.AppendLine("set \"LTF3_FORCE_SOFTWARE=1\"");
            script.AppendLine(Q(ruffleExe) + " " + ra.ToString() + " > " + Q(logFile) + " 2>&1");
            string launchScript = Path.Combine(runDir, "launch-" + safeCid + ".cmd");
            File.WriteAllText(launchScript, script.ToString(), Encoding.Default);
            ProcessStartInfo psi = new ProcessStartInfo();
            psi.FileName = "cmd.exe";
            psi.Arguments = "/c " + Q(launchScript);
            psi.WorkingDirectory = runDir;
            psi.UseShellExecute = true;
            psi.WindowStyle = ProcessWindowStyle.Hidden;
            Process np = Process.Start(psi);
            string nativePid = (np == null ? "0" : np.Id.ToString());
            Log("Launched native Steam Ruffle profile=" + prof.Id + " graphics=" + prof.NativeGraphics + " forceSoftware=" + prof.ForceSoftware +
                " power=" + power + " cid=" + cid + " port=" + port + " nativeCmdPid=" + nativePid + " ruffle=" + ruffleExe +
                " args=" + ra.ToString() + " log=" + logFile + " launchScript=" + launchScript + " originalBalance=" + originalBalance +
                " maxBonusPreset=" + maxBonusPreset + " nativePhysics=" + nativePhysics + " physics=" + physicsMode + " swf=" + swfPath + " autoRun=" + autoRunImport + " autoSettings=" + hasSettingsImport + " autoPlanner=" + hasPlannerImport);

            // The Steam launcher's Max bonus preset checkbox controls the
            // control panel for this launch: pass preset=maxbonus when checked
            // and preset=off when unchecked so the launcher choice is
            // authoritative over any older persisted control-panel setting.
            string uiUrl = "http://127.0.0.1:" + port + "/?native=1&nativeCid=" + Uri.EscapeDataString(cid) + "&gfx=" + Uri.EscapeDataString(prof.GfxParam) +
                "&preset=" + (maxBonusPreset ? "maxbonus" : "off");
            if (autoRunImport) uiUrl += "&autorun=1";
            LaunchResult res = new LaunchResult();
            res.Port = port;
            res.Cid = cid;
            res.Url = uiUrl;
            res.NativePid = nativePid;
            res.LogFile = logFile;
            res.ServerMessage = serverMsg;
            res.ConfigDir = configDir;
            res.SavesDir = savesDir;
            res.SessionFile = sessionFile;
            res.UserDataDir = Path.Combine(baseDir, "EdgeProfiles", "steam-control-" + prof.Id);
            res.NativePhysics = nativePhysics;
            res.SwfPath = swfPath;

            try
            {
                StringBuilder sess = new StringBuilder();
                sess.AppendLine("profile=" + prof.Id);
                sess.AppendLine("label=" + prof.Label);
                sess.AppendLine("nativeGraphics=" + prof.NativeGraphics);
                sess.AppendLine("forceSoftware=" + prof.ForceSoftware.ToString().ToLowerInvariant());
                sess.AppendLine("power=" + power);
                sess.AppendLine("originalBalance=" + (originalBalance ? "true" : "false"));
                sess.AppendLine("maxBonusPreset=" + (maxBonusPreset ? "true" : "false"));
                sess.AppendLine("nativePhysics=" + (nativePhysics ? "true" : "false"));
                sess.AppendLine("physics=" + physicsMode);
                sess.AppendLine("swf=" + swfPath);
                sess.AppendLine("autoRun=" + (autoRunImport ? "true" : "false"));
                sess.AppendLine("autoSettings=" + (hasSettingsImport ? "true" : "false"));
                sess.AppendLine("autoPlanner=" + (hasPlannerImport ? "true" : "false"));
                sess.AppendLine("autoRunMeta=" + autoRunMetaPath);
                if (!string.IsNullOrEmpty(settingsFilePath)) sess.AppendLine("settingsFile=" + settingsFilePath);
                if (!string.IsNullOrEmpty(plannerFilePath)) sess.AppendLine("plannerFile=" + plannerFilePath);
                sess.AppendLine("port=" + port);
                sess.AppendLine("cid=" + cid);
                sess.AppendLine("url=" + uiUrl);
                sess.AppendLine("nativePid=" + nativePid);
                sess.AppendLine("logFile=" + logFile);
                sess.AppendLine("configDir=" + configDir);
                sess.AppendLine("savesDir=" + savesDir);
                sess.AppendLine("serverMessage=" + serverMsg);
                sess.AppendLine("startedUtc=" + DateTime.UtcNow.ToString("o"));
                File.WriteAllText(sessionFile, sess.ToString(), Encoding.UTF8);
            }
            catch (Exception ex) { Log("Session file write failed: " + ex.Message); }

            if (openUi)
            {
                try { StartControlPanelEdge(edge, uiUrl, prof.Id); }
                catch (Exception ex)
                {
                    Log("Control panel Edge launch failed: " + ex.ToString());
                    throw new Exception("Native game launched (PID " + nativePid + "), but opening the control panel failed: " + ex.Message + ". Open this URL manually in Edge: " + uiUrl);
                }
            }
            return res;
        }

        // ---- Bring the native Steam Ruffle window to the foreground ----
        // The browser control panel calls POST /api/native/focus?cid=<cid>; the
        // server runs `LTF3TASSteam.exe --focus <cid>`. The native window title
        // contains [<cid>] (see the generated launch script), so this helper
        // restores/foregrounds exactly that backend's game window.
        private delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);
        [DllImport("user32.dll")] private static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);
        [DllImport("user32.dll")] private static extern int GetWindowTextLength(IntPtr hWnd);
        [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr hWnd);
        [DllImport("user32.dll")] private static extern bool ShowWindowAsync(IntPtr hWnd, int nCmdShow);
        [DllImport("user32.dll")] private static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
        [DllImport("user32.dll")] private static extern bool SetForegroundWindow(IntPtr hWnd);
        [DllImport("user32.dll")] private static extern bool BringWindowToTop(IntPtr hWnd);
        [DllImport("user32.dll")] private static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);
        [DllImport("kernel32.dll")] private static extern uint GetCurrentThreadId();
        [DllImport("user32.dll")] private static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);
        [DllImport("user32.dll")] private static extern void SwitchToThisWindow(IntPtr hWnd, bool fAltTab);
        [DllImport("user32.dll")] private static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);

        private static IntPtr _focusFound = IntPtr.Zero;
        private static string _focusNeedle = "";

        private static bool FocusEnumProc(IntPtr hWnd, IntPtr lParam)
        {
            try
            {
                if (!IsWindowVisible(hWnd)) return true;
                int len = GetWindowTextLength(hWnd);
                if (len <= 0) return true;
                StringBuilder sb = new StringBuilder(Math.Min(1024, len + 2));
                GetWindowText(hWnd, sb, sb.Capacity);
                string title = sb.ToString();
                if (title.IndexOf(_focusNeedle, StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    _focusFound = hWnd;
                    return false;
                }
            }
            catch { }
            return true;
        }

        private static int FocusNativeWindow(string cid)
        {
            if (string.IsNullOrEmpty(cid)) return 2;
            _focusFound = IntPtr.Zero;
            _focusNeedle = "[" + cid.Trim() + "]";
            try { EnumWindows(new EnumWindowsProc(FocusEnumProc), IntPtr.Zero); } catch { }
            if (_focusFound == IntPtr.Zero) return 2; // matching native game window not found
            IntPtr h = _focusFound;
            if (GetForegroundWindow() == h) return 0;
            try
            {
                uint targetPid;
                uint targetThread = GetWindowThreadProcessId(h, out targetPid);
                IntPtr fg = GetForegroundWindow();
                uint fgPid = 0;
                uint fgThread = fg != IntPtr.Zero ? GetWindowThreadProcessId(fg, out fgPid) : 0;
                uint cur = GetCurrentThreadId();
                bool attachedFg = false;
                bool attachedTarget = false;
                try
                {
                    if (fgThread != 0 && fgThread != cur) attachedFg = AttachThreadInput(cur, fgThread, true);
                    if (targetThread != 0 && targetThread != cur) attachedTarget = AttachThreadInput(cur, targetThread, true);
                    // Alt key tap + thread-input attach lets a background helper
                    // take foreground under Windows' foreground-lock rules.
                    keybd_event(0x12, 0, 0, UIntPtr.Zero);
                    ShowWindowAsync(h, 9); // SW_RESTORE
                    BringWindowToTop(h);
                    ShowWindow(h, 9);
                    SetForegroundWindow(h);
                    SwitchToThisWindow(h, true);
                    keybd_event(0x12, 0, 2, UIntPtr.Zero);
                }
                finally
                {
                    if (attachedTarget) AttachThreadInput(cur, targetThread, false);
                    if (attachedFg) AttachThreadInput(cur, fgThread, false);
                }
                Thread.Sleep(70);
                if (GetForegroundWindow() == h) return 0;
                // Fallback attempt if the first foreground change was denied.
                ShowWindowAsync(h, 9);
                SetForegroundWindow(h);
                Thread.Sleep(90);
                return GetForegroundWindow() == h ? 0 : 3; // 3 = found, foreground not confirmed
            }
            catch
            {
                return 1;
            }
        }

        private static string GetArgValue(string[] args, string name)
        {
            string prefix = "--" + name + "=";
            for (int i = 0; i < args.Length; i++)
            {
                string s = args[i];
                if (s.StartsWith(prefix, StringComparison.OrdinalIgnoreCase)) return s.Substring(prefix.Length);
                if (string.Equals(s, "--" + name, StringComparison.OrdinalIgnoreCase) && i + 1 < args.Length) return args[i + 1];
            }
            return null;
        }

        private static bool HasFlag(string[] args, string name)
        {
            for (int i = 0; i < args.Length; i++)
                if (string.Equals(args[i], "--" + name, StringComparison.OrdinalIgnoreCase)) return true;
            return false;
        }

        [STAThread]
        static int Main(string[] args)
        {
            string focusArg = GetArgValue(args, "focus");
            if (focusArg == null) focusArg = GetArgValue(args, "focus-cid");
            if (focusArg != null)
            {
                int rc = FocusNativeWindow(focusArg);
                Log("Focus native window cid=" + focusArg + " result=" + rc);
                try { Console.WriteLine("FOCUS cid=" + focusArg + " result=" + rc); } catch { }
                return rc;
            }
            string profileArg = GetArgValue(args, "profile");
            if (profileArg == null) profileArg = GetArgValue(args, "graphics");
            if (profileArg == null) profileArg = GetArgValue(args, "backend");
            if (profileArg != null)
            {
                try
                {
                    GfxProfile prof = FindProfile(profileArg);
                    if (prof == null)
                    {
                        Log("Unknown native profile: " + profileArg + " (valid: vulkan, dx12, gl, default, dx12_warp)");
                        return 2;
                    }
                    string power = GetArgValue(args, "power");
                    if (string.IsNullOrEmpty(power)) power = "auto";
                    power = power.Trim().ToLowerInvariant();
                    if (power == "integrated" || power == "lowpower" || power == "low-power") power = "low";
                    if (power == "high-performance" || power == "highperformance") power = "high";
                    if (power != "auto" && power != "high" && power != "low") power = "auto";
                    int port = 8788;
                    string portArg = GetArgValue(args, "port");
                    if (portArg != null)
                    {
                        int parsed;
                        if (!int.TryParse(portArg, out parsed) || parsed < 1 || parsed > 65535) { Log("Bad --port: " + portArg); return 2; }
                        port = parsed;
                    }
                    bool orig = HasFlag(args, "original-balance") || HasFlag(args, "originalbalance");
                    bool maxBonus = HasFlag(args, "max-bonus") || HasFlag(args, "maxbonus") || HasFlag(args, "max-bonus-preset");
                    bool nativePhysics = HasFlag(args, "native-physics") || HasFlag(args, "nativephysics") || HasFlag(args, "native-nape");
                    string presetArg = GetArgValue(args, "preset");
                    if (presetArg != null)
                    {
                        string pv = presetArg.Trim().ToLowerInvariant();
                        if (pv == "maxbonus" || pv == "max-bonus" || pv == "max_bonus" || pv == "on" || pv == "true" || pv == "1") maxBonus = true;
                        else if (pv == "off" || pv == "false" || pv == "0" || pv == "none" || pv == "custom" || pv == "stock") maxBonus = false;
                        else { Log("Bad --preset: " + presetArg + " (use maxbonus or off)"); return 2; }
                    }
                    bool noUi = HasFlag(args, "no-ui");
                    string steamDir = GetArgValue(args, "steam-dir");
                    string settingsFileArg = GetArgValue(args, "settings-file");
                    if (settingsFileArg == null) settingsFileArg = GetArgValue(args, "settings");
                    string plannerFileArg = GetArgValue(args, "planner-file");
                    if (plannerFileArg == null) plannerFileArg = GetArgValue(args, "planner");
                    string settingsPath = settingsFileArg == null ? "" : settingsFileArg.Trim().Trim('"');
                    string plannerPath = plannerFileArg == null ? "" : plannerFileArg.Trim().Trim('"');
                    string settingsText = null, plannerText = null;
                    try
                    {
                        if (settingsPath.Length > 0)
                        {
                            if (!File.Exists(settingsPath)) throw new Exception("Settings file not found: " + settingsPath);
                            settingsText = File.ReadAllText(settingsPath, Encoding.UTF8);
                            if (settingsText.Trim().Length == 0) throw new Exception("Settings file is empty: " + settingsPath);
                        }
                        if (plannerPath.Length > 0)
                        {
                            if (!File.Exists(plannerPath)) throw new Exception("Planner file not found: " + plannerPath);
                            plannerText = File.ReadAllText(plannerPath, Encoding.UTF8);
                            if (plannerText.Trim().Length == 0) throw new Exception("Planner file is empty: " + plannerPath);
                        }
                    }
                    catch (Exception exImp)
                    {
                        Log("CLI import file error: " + exImp.Message);
                        try { Console.Error.WriteLine(exImp.Message); } catch { }
                        return 2;
                    }
                    LaunchResult r = RunLaunch(prof, power, port, orig, maxBonus, nativePhysics, !noUi, steamDir, settingsText, plannerText, settingsPath, plannerPath);
                    try
                    {
                        Console.WriteLine("LAUNCHED profile=" + prof.Id + " port=" + r.Port + " cid=" + r.Cid + " physics=" + (r.NativePhysics ? "native-nape" : "as3-nape"));
                        Console.WriteLine("URL=" + r.Url);
                        Console.WriteLine("NATIVE_PID=" + r.NativePid);
                        Console.WriteLine("LOG=" + r.LogFile);
                        Console.WriteLine("SWF=" + r.SwfPath);
                        Console.WriteLine("SAVES=" + r.SavesDir);
                        Console.WriteLine("SESSION=" + r.SessionFile);
                    }
                    catch { }
                    return 0;
                }
                catch (Exception ex)
                {
                    Log("CLI launch error: " + ex.ToString());
                    try { Console.Error.WriteLine(ex.Message); } catch { }
                    return 1;
                }
            }

            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new LauncherForm());
            return 0;
        }
    }
}
