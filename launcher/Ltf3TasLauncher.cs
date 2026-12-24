using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Net;
using System.Text;
using System.Threading;
using System.Windows.Forms;

namespace Ltf3TasLauncher
{
    public class GfxProfile
    {
        public string Id;
        public string Label;
        public string Description;
        public string EdgeFlags;
        public string RendererParam;

        public GfxProfile(string id, string label, string description, string edgeFlags, string rendererParam)
        {
            Id = id;
            Label = label;
            Description = description;
            EdgeFlags = edgeFlags;
            RendererParam = rendererParam;
        }

        public override string ToString()
        {
            return Label;
        }
    }

    public class LauncherForm : Form
    {
        private ComboBox cmbProfile;
        private ComboBox cmbGpu;
        private TextBox txtPort;
        private Label lblDescription;
        private Label lblStatus;
        private Button btnLaunch;
        private Button btnClose;

        public LauncherForm()
        {
            Text = "Learn to Fly 3 TAS - Desktop Launcher";
            Width = 780;
            Height = 520;
            StartPosition = FormStartPosition.CenterScreen;
            FormBorderStyle = FormBorderStyle.FixedDialog;
            MaximizeBox = false;
            Font = new Font("Segoe UI", 9F);

            Label intro = new Label();
            intro.Left = 16;
            intro.Top = 14;
            intro.Width = 735;
            intro.Height = 56;
            intro.Text = "Starts the local TAS server (if needed) and opens the TAS UI in a dedicated Microsoft Edge app window with the selected native graphics backend flags. " +
                "The selected profile also sets the Ruffle renderer for that launch (WebGPU for DirectX 12/SwiftShader WebGPU, WGPU over WebGL for the ANGLE/Vulkan/D3D11/WARP/SwiftShader WebGL profiles). " +
                "Each profile uses its own Edge profile folder so different backends can run side by side.";
            Controls.Add(intro);

            Label l1 = new Label();
            l1.Left = 16; l1.Top = 86; l1.Width = 130; l1.Text = "Graphics backend:";
            Controls.Add(l1);
            cmbProfile = new ComboBox();
            cmbProfile.Left = 150; cmbProfile.Top = 82; cmbProfile.Width = 590;
            cmbProfile.DropDownStyle = ComboBoxStyle.DropDownList;
            for (int i = 0; i < Program.Profiles.Length; i++) cmbProfile.Items.Add(Program.Profiles[i]);
            cmbProfile.SelectedIndex = 0;
            cmbProfile.SelectedIndexChanged += new EventHandler(ProfileChanged);
            Controls.Add(cmbProfile);

            Label l2 = new Label();
            l2.Left = 16; l2.Top = 124; l2.Width = 130; l2.Text = "GPU preference:";
            Controls.Add(l2);
            cmbGpu = new ComboBox();
            cmbGpu.Left = 150; cmbGpu.Top = 120; cmbGpu.Width = 230;
            cmbGpu.DropDownStyle = ComboBoxStyle.DropDownList;
            cmbGpu.Items.Add("Auto");
            cmbGpu.Items.Add("High-performance GPU");
            cmbGpu.Items.Add("Integrated / low-power GPU");
            cmbGpu.SelectedIndex = 0;
            Controls.Add(cmbGpu);

            Label l3 = new Label();
            l3.Left = 400; l3.Top = 124; l3.Width = 90; l3.Text = "Server port:";
            Controls.Add(l3);
            txtPort = new TextBox();
            txtPort.Left = 495; txtPort.Top = 120; txtPort.Width = 90;
            txtPort.Text = "8788";
            Controls.Add(txtPort);

            lblDescription = new Label();
            lblDescription.Left = 16; lblDescription.Top = 166; lblDescription.Width = 735; lblDescription.Height = 86;
            lblDescription.BorderStyle = BorderStyle.FixedSingle;
            lblDescription.Padding = new Padding(8);
            lblDescription.BackColor = Color.FromArgb(247, 247, 247);
            Controls.Add(lblDescription);

            Label note = new Label();
            note.Left = 16; note.Top = 262; note.Width = 735; note.Height = 58;
            note.Text = "Note: native desktop OpenGL is not offered here because Microsoft Edge/Chromium on Windows falls back ANGLE OpenGL requests to Direct3D 11 (or software SwiftShader). " +
                "Use the Steam launcher's own desktop Ruffle/AIR if you specifically need native OpenGL. Vulkan here is ANGLE's native Vulkan WebGL backend. DirectX 12 uses ANGLE's Direct3D 11on12 backend (a Direct3D 12 device underneath WebGL) because the bundled web Ruffle's separate WebGPU renderer hangs while booting this SWF in current Edge; " +
                "DirectX 11 uses ANGLE Direct3D 11. The TAS rendering panel (#renderStatus / rendererInfo().browserGpu) reports the actual WebGL/WebGPU GPU strings so you can verify which backend is active.";
            Controls.Add(note);

            lblStatus = new Label();
            lblStatus.Left = 16; lblStatus.Top = 334; lblStatus.Width = 735; lblStatus.Height = 110;
            lblStatus.BorderStyle = BorderStyle.FixedSingle;
            lblStatus.Padding = new Padding(8);
            lblStatus.Text = "Ready.";
            Controls.Add(lblStatus);

            btnLaunch = new Button();
            btnLaunch.Left = 566; btnLaunch.Top = 456; btnLaunch.Width = 90; btnLaunch.Height = 28;
            btnLaunch.Text = "Launch";
            btnLaunch.Click += new EventHandler(LaunchClicked);
            Controls.Add(btnLaunch);

            btnClose = new Button();
            btnClose.Left = 662; btnClose.Top = 456; btnClose.Width = 90; btnClose.Height = 28;
            btnClose.Text = "Close";
            btnClose.Click += new EventHandler(CloseClicked);
            Controls.Add(btnClose);

            AcceptButton = btnLaunch;
            CancelButton = btnClose;
            ProfileChanged(null, null);
        }

        private void ProfileChanged(object sender, EventArgs e)
        {
            GfxProfile p = cmbProfile.SelectedItem as GfxProfile;
            if (p != null) lblDescription.Text = p.Label + "\r\n" + p.Description;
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
            string gpu = "auto";
            if (cmbGpu.SelectedIndex == 1) gpu = "high";
            else if (cmbGpu.SelectedIndex == 2) gpu = "low";
            btnLaunch.Enabled = false;
            lblStatus.Text = "Launching " + p.Label + " ...";
            Application.DoEvents();
            try
            {
                LaunchResult r = Program.RunLaunch(p, gpu, port, 0, false, false);
                lblStatus.Text = "Launched " + p.Label + ".\r\nURL: " + r.Url + "\r\nServer: " + r.ServerMessage + "\r\nEdge profile: " + r.UserDataDir;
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

    public class LaunchResult
    {
        public string Url;
        public string UserDataDir;
        public string ServerMessage;
    }

    static class Program
    {
        public static readonly GfxProfile[] Profiles = new GfxProfile[]
        {
            new GfxProfile("auto", "Auto (Edge default: ANGLE D3D11 + Ruffle WGPU over WebGL)",
                "No Edge graphics flag override. Edge uses its default Windows GPU path (WebGL through ANGLE Direct3D 11) and the launcher selects Ruffle WGPU over WebGL for a stable launch.",
                "", "wgpu-webgl"),
            new GfxProfile("vulkan", "Vulkan (ANGLE Vulkan + Ruffle WGPU over WebGL)",
                "Native Vulkan GPU path through ANGLE WebGL (Edge flag --use-angle=vulkan) with Ruffle set to WGPU over WebGL. Verified on this PC: WebGL probe reports an NVIDIA Vulkan 1.4 ANGLE renderer and the TAS bridge connects.",
                "--use-angle=vulkan", "wgpu-webgl"),
            new GfxProfile("dx12", "DirectX 12 (ANGLE D3D11on12 + Ruffle WGPU over WebGL)",
                "Direct3D 12 device through ANGLE's Direct3D 11on12 WebGL backend (Edge flag --use-angle=d3d11on12) with Ruffle set to WGPU over WebGL. The browser's separate WebGPU/Dawn renderer is not used because the bundled web Ruffle WebGPU renderer hangs while booting this SWF in current Edge; D3D11on12 gives a working Direct3D 12-backed path.",
                "--use-angle=d3d11on12", "wgpu-webgl"),
            new GfxProfile("d3d11", "DirectX 11 (ANGLE D3D11 + Ruffle WGPU over WebGL)",
                "Native Direct3D 11 through ANGLE WebGL (Edge flag --use-angle=d3d11) with Ruffle set to WGPU over WebGL. This is the standard Windows Chromium WebGL path.",
                "--use-angle=d3d11", "wgpu-webgl"),
            new GfxProfile("warp", "DirectX 11 WARP software (ANGLE D3D11 WARP + Ruffle WGPU over WebGL)",
                "Software CPU rasterizer through ANGLE's Direct3D 11 WARP backend (Edge flag --use-angle=d3d11-warp) with Ruffle set to WGPU over WebGL. Reports the Microsoft Basic Render Driver; useful when hardware GPU rendering fails, but slow.",
                "--use-angle=d3d11-warp", "wgpu-webgl"),
            new GfxProfile("swiftshader_gl", "SwiftShader WebGL software (ANGLE SwiftShader + Ruffle WGPU over WebGL)",
                "Software CPU rendering through ANGLE's SwiftShader Vulkan WebGL backend (Edge flag --use-angle=swiftshader) with Ruffle set to WGPU over WebGL. Useful for deterministic/software fallback testing.",
                "--use-angle=swiftshader", "wgpu-webgl"),
            new GfxProfile("d3d11on12", "DirectX 11 on 12 (ANGLE D3D11on12 + Ruffle WGPU over WebGL)",
                "Alias profile for ANGLE's Direct3D 11on12 WebGL path (same backend as DirectX 12 in this launcher) with Ruffle set to WGPU over WebGL.",
                "--use-angle=d3d11on12", "wgpu-webgl")
        };

        public static string AppDataDir()
        {
            string baseDir = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            return Path.Combine(baseDir, "LTF3TAS");
        }

        public static void Log(string msg)
        {
            try
            {
                string dir = AppDataDir();
                Directory.CreateDirectory(dir);
                File.AppendAllText(Path.Combine(dir, "launcher.log"),
                    DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss.fff") + " " + msg + "\r\n", Encoding.UTF8);
            }
            catch { }
        }

        private static GfxProfile FindProfile(string id)
        {
            string want = (id == null ? "" : id.Trim().ToLowerInvariant());
            if (want == "default" || want == "open_url" || want == "browser") want = "auto";
            if (want == "d3d11_warp" || want == "angle-warp") want = "warp";
            if (want == "swiftshader") want = "swiftshader_gl";
            for (int i = 0; i < Profiles.Length; i++)
            {
                if (Profiles[i].Id == want) return Profiles[i];
            }
            return null;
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
                    string p = Path.Combine(parts[i].Trim('"'), exeName);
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
            throw new Exception("Could not find the ltf3-tas-beta project root (server.js/web/index.html/swf/LtF3_tas_beta.swf). Keep LTF3TASLauncher.exe in ltf3-tas-beta\\launcher\\ or run it with the project root as the current directory.");
        }

        private static bool HttpContains(string url, string needle, int timeoutMs)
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
                    if ((int)resp.StatusCode != 200) return false;
                    using (StreamReader sr = new StreamReader(resp.GetResponseStream(), Encoding.UTF8))
                    {
                        string body = sr.ReadToEnd();
                        return body.IndexOf(needle, StringComparison.OrdinalIgnoreCase) >= 0;
                    }
                }
            }
            catch { return false; }
        }

        private static bool ServerReady(int port, int timeoutMs)
        {
            return HttpContains("http://127.0.0.1:" + port + "/api/health", "ok", timeoutMs) &&
                   HttpContains("http://127.0.0.1:" + port + "/", "Learn to Fly 3 TAS", timeoutMs);
        }

        private static string EnsureServer(string repoRoot, int port, out bool started)
        {
            started = false;
            if (ServerReady(port, 700)) return "already running on port " + port + " (reused)";
            string node = FindNode();
            if (node == null) throw new Exception("node.exe was not found. Install Node.js or add it to PATH so the local TAS server can start.");
            ProcessStartInfo psi = new ProcessStartInfo();
            psi.FileName = node;
            psi.Arguments = "server.js";
            psi.WorkingDirectory = repoRoot;
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
            psi.EnvironmentVariables["PORT"] = port.ToString();
            Process p = Process.Start(psi);
            started = true;
            Log("Started TAS server node=" + node + " pid=" + (p == null ? 0 : p.Id) + " port=" + port + " root=" + repoRoot);
            DateTime deadline = DateTime.UtcNow.AddSeconds(12);
            while (DateTime.UtcNow < deadline)
            {
                if (ServerReady(port, 500))
                    return "started node server.js on port " + port + " (pid " + (p == null ? 0 : p.Id) + ")";
                Thread.Sleep(250);
            }
            throw new Exception("Local TAS server did not become ready on http://127.0.0.1:" + port + "/ within 12 seconds. Check that port " + port + " is free and Node.js can run " + Path.Combine(repoRoot, "server.js") + ".");
        }

        public static LaunchResult RunLaunch(GfxProfile prof, string gpuMode, int port, int debugPort, bool headless, bool noApp)
        {
            if (prof == null) throw new Exception("Unknown graphics profile.");
            string repoRoot = FindRepoRoot();
            string edge = FindEdge();
            if (edge == null) throw new Exception("Microsoft Edge was not found. Install Edge or use the normal browser TAS page.");

            bool started = false;
            string serverMsg = EnsureServer(repoRoot, port, out started);

            string url = "http://127.0.0.1:" + port + "/?gfx=" + Uri.EscapeDataString(prof.Id);
            if (!string.IsNullOrEmpty(prof.RendererParam))
                url += "&renderer=" + Uri.EscapeDataString(prof.RendererParam);

            string profileKey = prof.Id + "-" + gpuMode + (headless ? "-headless" : "");
            string userDataDir = Path.Combine(AppDataDir(), "EdgeProfiles", profileKey);
            Directory.CreateDirectory(userDataDir);

            StringBuilder a = new StringBuilder();
            bool useApp = !headless && !noApp;
            if (useApp) a.Append("--app=\"" + url + "\" ");
            else a.Append("\"" + url + "\" ");
            a.Append("--user-data-dir=\"" + userDataDir + "\" ");
            a.Append("--no-first-run --no-default-browser-check ");
            a.Append("--disable-background-timer-throttling --disable-renderer-backgrounding --disable-backgrounding-occluded-windows ");
            if (headless) a.Append("--headless=new --disable-gpu-sandbox ");
            if (debugPort > 0) a.Append("--remote-debugging-port=" + debugPort + " ");
            if (gpuMode == "high") a.Append("--force_high_performance_gpu ");
            else if (gpuMode == "low") a.Append("--force_low_power_gpu ");
            if (!string.IsNullOrEmpty(prof.EdgeFlags)) a.Append(prof.EdgeFlags + " ");

            ProcessStartInfo psi = new ProcessStartInfo();
            psi.FileName = edge;
            psi.Arguments = a.ToString();
            psi.UseShellExecute = true;
            Process ep = Process.Start(psi);
            Log("Launched Edge profile=" + prof.Id + " gpu=" + gpuMode + " pid=" + (ep == null ? 0 : ep.Id) +
                " url=" + url + " edge=" + edge + " args=" + psi.Arguments);

            LaunchResult res = new LaunchResult();
            res.Url = url;
            res.UserDataDir = userDataDir;
            res.ServerMessage = serverMsg;
            return res;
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
            string profileArg = GetArgValue(args, "profile");
            if (profileArg == null) profileArg = GetArgValue(args, "graphics");
            if (profileArg == null) profileArg = GetArgValue(args, "launch");
            if (profileArg != null)
            {
                try
                {
                    GfxProfile prof = FindProfile(profileArg);
                    if (prof == null)
                    {
                        Log("Unknown profile: " + profileArg + " (valid: auto, vulkan, dx12, d3d11, d3d11on12, warp, swiftshader_gl)");
                        return 2;
                    }
                    string gpu = GetArgValue(args, "gpu");
                    if (string.IsNullOrEmpty(gpu)) gpu = "auto";
                    gpu = gpu.Trim().ToLowerInvariant();
                    if (gpu == "integrated" || gpu == "low-power" || gpu == "lowpower") gpu = "low";
                    if (gpu == "high-performance" || gpu == "highperformance") gpu = "high";
                    if (gpu != "auto" && gpu != "high" && gpu != "low") gpu = "auto";
                    int port = 8788;
                    string portArg = GetArgValue(args, "port");
                    if (portArg != null)
                    {
                        int parsed;
                        if (!int.TryParse(portArg, out parsed) || parsed < 1 || parsed > 65535) { Log("Bad --port: " + portArg); return 2; }
                        port = parsed;
                    }
                    int debugPort = 0;
                    string dbgArg = GetArgValue(args, "debug-port");
                    if (dbgArg != null) int.TryParse(dbgArg, out debugPort);
                    bool headless = HasFlag(args, "headless");
                    bool noApp = HasFlag(args, "no-app");
                    RunLaunch(prof, gpu, port, debugPort, headless, noApp);
                    return 0;
                }
                catch (Exception ex)
                {
                    Log("CLI launch error: " + ex.ToString());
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
