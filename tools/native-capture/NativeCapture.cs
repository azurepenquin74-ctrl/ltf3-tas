using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

// Native Steam Ruffle window capture helper for the TAS control panel's
// Attempt Batch best-run video recorder.
//
// Finds the native Ruffle window whose title contains "[<cid>]", captures its
// client area straight from the screen with StretchBlt into the scaled output
// when the window is foreground (fast path for Vulkan/DX12), otherwise with
// PrintWindow(PW_CLIENTONLY | PW_RENDERFULLCONTENT), JPEG-encodes each frame
// and writes framed records to stdout (paced to --fps, default 65; --width
// default 960; --quality default 70):
//   uint32 little-endian jpegLength
//   uint32 little-endian elapsedMs
//   jpeg bytes
// The server relays this stream to the control panel page, which draws the
// frames onto an offscreen canvas and encodes them with MediaRecorder.
class NativeCapture
{
    delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr hWnd, StringBuilder sb, int max);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr hWnd);
    [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr hWnd, out RECT r);
    [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr hWnd, ref POINT p);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool PrintWindow(IntPtr hWnd, IntPtr hdcBlt, uint nFlags);
    [DllImport("user32.dll")] static extern bool IsWindow(IntPtr hWnd);
    [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr hWnd);
    [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr hWnd, IntPtr hDC);
    [DllImport("gdi32.dll")] static extern bool BitBlt(IntPtr hdcDest, int xdest, int ydest, int w, int h, IntPtr hdcSrc, int xsrc, int ysrc, uint rop);
    [DllImport("gdi32.dll")] static extern bool StretchBlt(IntPtr hdcDest, int xdest, int ydest, int wdest, int hdest, IntPtr hdcSrc, int xsrc, int ysrc, int wsrc, int hsrc, uint rop);
    [DllImport("gdi32.dll")] static extern int SetStretchBltMode(IntPtr hdc, int mode);

    struct RECT { public int Left, Top, Right, Bottom; }
    struct POINT { public int X, Y; }

    static IntPtr found = IntPtr.Zero;
    static string wantTitle = "";

    static bool EnumCb(IntPtr hWnd, IntPtr lParam)
    {
        if (!IsWindowVisible(hWnd)) return true;
        StringBuilder sb = new StringBuilder(512);
        GetWindowText(hWnd, sb, sb.Capacity);
        string title = sb.ToString();
        if (title.IndexOf(wantTitle, StringComparison.OrdinalIgnoreCase) >= 0)
        {
            found = hWnd;
            return false;
        }
        return true;
    }

    static IntPtr FindWindow(string cid, int timeoutMs)
    {
        wantTitle = "[" + cid + "]";
        Stopwatch sw = Stopwatch.StartNew();
        while (sw.ElapsedMilliseconds < timeoutMs)
        {
            found = IntPtr.Zero;
            EnumWindows(EnumCb, IntPtr.Zero);
            if (found != IntPtr.Zero && IsWindow(found)) return found;
            Thread.Sleep(100);
        }
        return IntPtr.Zero;
    }

    static void WriteUInt32(Stream s, uint v)
    {
        s.WriteByte((byte)(v & 0xFF));
        s.WriteByte((byte)((v >> 8) & 0xFF));
        s.WriteByte((byte)((v >> 16) & 0xFF));
        s.WriteByte((byte)((v >> 24) & 0xFF));
    }

    static int Main(string[] args)
    {
        string cid = "";
        int targetFps = 65;
        int maxWidth = 960;
        long quality = 70;
        for (int i = 0; i < args.Length; i++)
        {
            string a = args[i];
            string v = (i + 1 < args.Length) ? args[i + 1] : "";
            if (a == "--cid") { cid = v; i++; }
            else if (a == "--fps") { int.TryParse(v, out targetFps); i++; }
            else if (a == "--width") { int.TryParse(v, out maxWidth); i++; }
            else if (a == "--quality") { long.TryParse(v, out quality); i++; }
        }
        if (string.IsNullOrEmpty(cid)) { Console.Error.WriteLine("NativeCapture: --cid required"); return 2; }
        if (targetFps < 1) targetFps = 1;
        if (targetFps > 120) targetFps = 120;
        if (maxWidth < 160) maxWidth = 160;
        if (maxWidth > 1920) maxWidth = 1920;
        if (quality < 20) quality = 20;
        if (quality > 95) quality = 95;

        IntPtr hwnd = FindWindow(cid, 20000);
        if (hwnd == IntPtr.Zero)
        {
            Console.Error.WriteLine("NativeCapture: window with [" + cid + "] not found");
            return 2;
        }

        ImageCodecInfo jpegCodec = null;
        foreach (ImageCodecInfo c in ImageCodecInfo.GetImageEncoders())
        {
            if (c.FormatID == ImageFormat.Jpeg.Guid) { jpegCodec = c; break; }
        }
        if (jpegCodec == null) { Console.Error.WriteLine("NativeCapture: JPEG codec unavailable"); return 3; }
        EncoderParameters encParams = new EncoderParameters(1);
        encParams.Param[0] = new EncoderParameter(System.Drawing.Imaging.Encoder.Quality, quality);

        Stream stdout = Console.OpenStandardOutput();
        Stopwatch clock = Stopwatch.StartNew();
        double intervalMs = 1000.0 / targetFps;
        double nextCaptureMs = 0;
        int lastW = -1, lastH = -1, outW = -1, outH = -1;
        Bitmap full = null, scaled = null;
        Graphics gFull = null, gScaled = null;
        MemoryStream jpg = new MemoryStream(256 * 1024);

        try
        {
            while (true)
            {
                if (!IsWindow(hwnd) || !IsWindowVisible(hwnd))
                {
                    // Window can be recreated/hidden briefly; try to re-find it.
                    IntPtr again = FindWindow(cid, 2500);
                    if (again == IntPtr.Zero) break;
                    hwnd = again;
                }
                RECT rc;
                if (!GetClientRect(hwnd, out rc)) break;
                int w = rc.Right - rc.Left;
                int h = rc.Bottom - rc.Top;
                if (w < 2 || h < 2) { Thread.Sleep(5); continue; }
                if (full == null || w != lastW || h != lastH)
                {
                    if (gFull != null) gFull.Dispose();
                    if (gScaled != null) gScaled.Dispose();
                    if (full != null) full.Dispose();
                    if (scaled != null) scaled.Dispose();
                    outW = w > maxWidth ? maxWidth : w;
                    outH = (int)Math.Round(h * (double)outW / (double)w);
                    if (outH < 2) outH = 2;
                    full = new Bitmap(w, h, PixelFormat.Format32bppArgb);
                    scaled = new Bitmap(outW, outH, PixelFormat.Format32bppArgb);
                    gFull = Graphics.FromImage(full);
                    gScaled = Graphics.FromImage(scaled);
                    gScaled.InterpolationMode = InterpolationMode.Bilinear;
                    gScaled.PixelOffsetMode = PixelOffsetMode.Half;
                    gScaled.CompositingMode = CompositingMode.SourceCopy;
                    lastW = w; lastH = h;
                }
                bool printed = false;
                bool scaledDirectly = false;
                try
                {
                    // When the native game window is foreground, StretchBlt the
                    // client rect straight from the screen into the scaled
                    // output bitmap (much faster than PrintWindow on large
                    // Vulkan/DX12 surfaces). Fall back to PrintWindow when
                    // another window is on top.
                    if (GetForegroundWindow() == hwnd)
                    {
                        POINT pt = new POINT();
                        ClientToScreen(hwnd, ref pt);
                        IntPtr screenDc = GetDC(IntPtr.Zero);
                        if (screenDc != IntPtr.Zero)
                        {
                            IntPtr sdc = gScaled.GetHdc();
                            try
                            {
                                bool sameSize = (outW == w && outH == h);
                                if (sameSize) printed = BitBlt(sdc, 0, 0, outW, outH, screenDc, pt.X, pt.Y, 0x00CC0020);
                                else
                                {
                                    SetStretchBltMode(sdc, 3); // COLORONCOLOR (fast)
                                    printed = StretchBlt(sdc, 0, 0, outW, outH, screenDc, pt.X, pt.Y, w, h, 0x00CC0020);
                                }
                                scaledDirectly = printed;
                            }
                            finally { try { gScaled.ReleaseHdc(sdc); } catch (Exception) {} ReleaseDC(IntPtr.Zero, screenDc); }
                        }
                    }
                    if (!printed)
                    {
                        IntPtr hdc = gFull.GetHdc();
                        try { printed = PrintWindow(hwnd, hdc, 3); }
                        finally { gFull.ReleaseHdc(hdc); }
                    }
                }
                catch (Exception ex) { Console.Error.WriteLine("NativeCapture: capture error: " + ex.Message); }
                if (!printed)
                {
                    Thread.Sleep(10);
                    continue;
                }
                try
                {
                    if (!scaledDirectly) { gScaled.DrawImage(full, 0, 0, outW, outH); }
                    jpg.SetLength(0);
                    scaled.Save(jpg, jpegCodec, encParams);
                    byte[] data = jpg.GetBuffer();
                    int len = (int)jpg.Length;
                    if (len > 0)
                    {
                        uint elapsed = (uint)clock.ElapsedMilliseconds;
                        WriteUInt32(stdout, (uint)len);
                        WriteUInt32(stdout, elapsed);
                        stdout.Write(data, 0, len);
                        stdout.Flush();
                    }
                }
                catch (Exception ex) { Console.Error.WriteLine("NativeCapture: encode/write error: " + ex.Message); }
                double now = clock.Elapsed.TotalMilliseconds;
                nextCaptureMs += intervalMs;
                if (nextCaptureMs < now) nextCaptureMs = now; // fell behind: run as fast as possible
                double wait = nextCaptureMs - now;
                if (wait > 1.5) Thread.Sleep((int)Math.Floor(wait));
                else if (wait > 0) Thread.SpinWait(200);
            }
        }
        finally
        {
            try { if (gFull != null) gFull.Dispose(); } catch (Exception) {}
            try { if (gScaled != null) gScaled.Dispose(); } catch (Exception) {}
            try { if (full != null) full.Dispose(); } catch (Exception) {}
            try { if (scaled != null) scaled.Dispose(); } catch (Exception) {}
            try { jpg.Dispose(); } catch (Exception) {}
        }
        return 0;
    }
}
