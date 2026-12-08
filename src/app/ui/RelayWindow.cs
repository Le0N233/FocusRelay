using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
using System.Windows.Forms;

public class RelayWindow : Form
{
    private const int WmGetMinMaxInfo = 0x0024, WmNcCalcSize = 0x0083, WmNcHitTest = 0x0084;
    private const int WmNcPaint = 0x0085, WmNcActivate = 0x0086;
    private const int WmNcLeftDown = 0x00A1, WmNcLeftDoubleClick = 0x00A3, WmSysCommand = 0x0112;
    private const int HtClient = 1, HtCaption = 2, HtLeft = 10, HtRight = 11, HtTop = 12;
    private const int HtTopLeft = 13, HtTopRight = 14, HtBottom = 15, HtBottomLeft = 16, HtBottomRight = 17;
    private const int WsSystemMenu = 0x00080000, WsMinimizeBox = 0x00020000, WsMaximizeBox = 0x00010000;
    private const int ScSize = 0xF000, ScMaximize = 0xF030;
    private const int DwmWindowCornerPreference = 33, DwmRound = 2;

    [StructLayout(LayoutKind.Sequential)]
    private struct MinMaxInfo { public Point Reserved, MaxSize, MaxPosition, MinTrack, MaxTrack; }

    [DllImport("dwmapi.dll")]
    private static extern int DwmSetWindowAttribute(IntPtr window, int attribute, ref int value, int size);

    [DllImport("user32.dll")]
    private static extern bool ReleaseCapture();

    [DllImport("user32.dll")]
    private static extern IntPtr SendMessage(IntPtr window, int message, IntPtr wParam, IntPtr lParam);

    private Panel caption;
    private RelayChromeButton captionMaximize, captionClose;
    private float? captionScale;

    public Panel ContentPanel { get; private set; }
    public int HeaderDragHeight { get; set; }
    public int CaptionHeight { get { return caption == null ? 0 : caption.Height; } }
    public bool SageChrome { get; set; }

    public RelayWindow()
    {
        FormBorderStyle = FormBorderStyle.None;
        DoubleBuffered = true;
        MaximizeBox = false;
        MinimizeBox = false;
        BackColor = ColorTranslator.FromHtml("#F5F5EC");
    }

    protected override CreateParams CreateParams
    {
        get
        {
            var style = base.CreateParams;
            // Do NOT add WS_THICKFRAME here: on WinForms FormBorderStyle.None,
            // WS_THICKFRAME causes DefWindowProc to paint stray white Win32
            // non-client caption bars during focus/dialog transitions.
            // Border resize is handled cleanly via WM_NCHITTEST below.
            if (MinimizeBox) style.Style |= WsMinimizeBox | WsSystemMenu;
            if (MaximizeBox) style.Style |= WsMaximizeBox;
            return style;
        }
    }

    protected override Size SizeFromClientSize(Size clientSize)
    {
        return clientSize;
    }

    protected override void SetClientSizeCore(int width, int height)
    {
        SetBounds(Left, Top, width, height, BoundsSpecified.Size);
        if (IsHandleCreated) UpdateBounds();
        else UpdateBounds(Left, Top, Width, Height, Width, Height);
    }

    public void AddCaptionStrip()
    {
        if (caption != null) return;
        ContentPanel = new Panel { Dock = DockStyle.Fill, TabStop = false };
        caption = new CaptionSurface { Dock = DockStyle.Top, TabStop = false };
        captionMaximize = new RelayChromeButton(RelayChromeAction.Maximize);
        captionClose = new RelayChromeButton(RelayChromeAction.Close);
        caption.Controls.Add(captionMaximize);
        caption.Controls.Add(captionClose);
        CancelButton = captionClose;
        caption.Resize += delegate { PositionCaptionButtons(); };
        Controls.Add(ContentPanel);
        Controls.Add(caption);
        caption.SendToBack();
        UpdateCaption();
    }

    public void SetCaptionScale(float scale)
    {
        captionScale = scale;
        UpdateCaption();
    }

    public void AddDragSurface(Control surface)
    {
        surface.MouseDown += delegate(object sender, MouseEventArgs e)
        {
            if (e.Button == MouseButtons.Left)
            {
                ReleaseCapture();
                var point = ((Control)sender).PointToScreen(e.Location);
                var coords = new IntPtr(unchecked((point.Y << 16) | (point.X & 0xffff)));
                SendMessage(Handle, WmNcLeftDown, new IntPtr(HtCaption), coords);
            }
        };
    }

    private float ScaleForCaption { get { return captionScale ?? DeviceDpi / 96f; } }

    protected override void OnHandleCreated(EventArgs e)
    {
        base.OnHandleCreated(e);
        ApplyDwmFrame();
        UpdateCaption();
    }

    private void ApplyDwmFrame()
    {
        try
        {
            // Windows 11 DWM rounded corners automatically supply native
            // rounded clipping and drop shadow without extending glass margins
            // into GDI 24-bit surfaces (which causes white rim artifacts).
            int preference = DwmRound;
            DwmSetWindowAttribute(Handle, DwmWindowCornerPreference, ref preference, sizeof(int));
        }
        catch (DllNotFoundException) { }
        catch (EntryPointNotFoundException) { }
    }

    protected override void OnShown(EventArgs e)
    {
        UpdateCaption();
        base.OnShown(e);
    }

    protected override void OnDpiChanged(DpiChangedEventArgs e)
    {
        base.OnDpiChanged(e);
        UpdateCaption();
    }

    private void UpdateCaption()
    {
        if (caption == null) return;
        int inset = MaximizeBox ? (int)Math.Ceiling(6 * ScaleForCaption) : 1;
        Padding = new Padding(inset);
        caption.Height = (int)Math.Round(30 * ScaleForCaption);
        captionMaximize.Visible = MaximizeBox;
        PositionCaptionButtons();
    }

    private void PositionCaptionButtons()
    {
        float scale = ScaleForCaption;
        int buttonWidth = (int)Math.Round(36 * scale);
        int margin = (int)Math.Round(2 * scale);
        int closeLeft = Math.Max(0, caption.ClientSize.Width - buttonWidth - margin);
        int buttonHeight = Math.Max(1, caption.ClientSize.Height - margin * 2);
        captionClose.SetBounds(closeLeft, margin, buttonWidth, buttonHeight);
        captionMaximize.SetBounds(Math.Max(0, closeLeft - buttonWidth - margin), margin, buttonWidth, buttonHeight);
    }

    protected override void OnResize(EventArgs e)
    {
        base.OnResize(e);
        if (captionMaximize != null)
        {
            captionMaximize.AccessibleName = WindowState == FormWindowState.Maximized ? "Restore window" : "Maximize window";
            captionMaximize.Invalidate();
        }
        Invalidate();
    }

    protected override void OnPaintBackground(PaintEventArgs e)
    {
        base.OnPaintBackground(e);
        if (ClientSize.Width < 2 || ClientSize.Height < 2) return;
        Color ink = SystemInformation.HighContrast ? SystemColors.WindowText :
            ColorTranslator.FromHtml(SageChrome ? "#C5D1C4" : "#CFD8CA");
        using (var border = new Pen(ink)) e.Graphics.DrawRectangle(border, 0, 0, ClientSize.Width - 1, ClientSize.Height - 1);
    }

    internal void ToggleMaximize()
    {
        if (MaximizeBox) WindowState = WindowState == FormWindowState.Maximized ? FormWindowState.Normal : FormWindowState.Maximized;
    }

    protected override void WndProc(ref Message message)
    {
        switch (message.Msg)
        {
            case WmNcCalcSize:
                message.Result = IntPtr.Zero;
                return;
            case WmNcPaint:
                message.Result = IntPtr.Zero;
                return;
            case WmNcActivate:
                // Prevent DefWindowProc from drawing classic white Win32
                // caption bars when focus moves to/from child dialogs.
                message.Result = new IntPtr(1);
                return;
            case WmNcHitTest:
                int packed = message.LParam.ToInt32();
                var point = PointToClient(new Point(unchecked((short)packed), unchecked((short)(packed >> 16))));
                message.Result = new IntPtr(HitTestClient(point));
                return;
            case WmNcLeftDoubleClick:
                if (message.WParam.ToInt32() == HtCaption && MaximizeBox) { ToggleMaximize(); return; }
                break;
            case WmGetMinMaxInfo:
                base.WndProc(ref message);
                var screen = Screen.FromHandle(message.HWnd);
                var info = (MinMaxInfo)Marshal.PtrToStructure(message.LParam, typeof(MinMaxInfo));
                info.MaxPosition = new Point(screen.WorkingArea.Left - screen.Bounds.Left, screen.WorkingArea.Top - screen.Bounds.Top);
                info.MaxSize = new Point(screen.WorkingArea.Width, screen.WorkingArea.Height);
                Marshal.StructureToPtr(info, message.LParam, false);
                return;
            case WmSysCommand:
                int command = message.WParam.ToInt32() & 0xfff0;
                if (!MaximizeBox && (command == ScSize || command == ScMaximize)) return;
                break;
        }
        base.WndProc(ref message);
    }

    private int HitTestClient(Point point)
    {
        if (MaximizeBox && WindowState == FormWindowState.Normal)
        {
            int grip = (int)Math.Ceiling(6 * DeviceDpi / 96f);
            bool top = point.Y < grip, bottom = point.Y >= ClientSize.Height - grip;
            if (point.X < grip) return top ? HtTopLeft : bottom ? HtBottomLeft : HtLeft;
            if (point.X >= ClientSize.Width - grip) return top ? HtTopRight : bottom ? HtBottomRight : HtRight;
            if (top) return HtTop;
            if (bottom) return HtBottom;
        }
        int dragHeight = caption == null ? HeaderDragHeight : caption.Bottom;
        return point.Y < dragHeight ? HtCaption : HtClient;
    }

    private sealed class CaptionSurface : Panel
    {
        protected override void WndProc(ref Message message)
        {
            if (message.Msg == WmNcHitTest) { message.Result = new IntPtr(-1); return; }
            base.WndProc(ref message);
        }
    }
}

public enum RelayChromeAction { Minimize, Maximize, Close }

public sealed class RelayChromeButton : Button
{
    private readonly RelayChromeAction action;
    private bool hover;

    public RelayChromeButton(RelayChromeAction action)
    {
        this.action = action;
        AccessibleName = action + " window";
        TabStop = false;
        FlatStyle = FlatStyle.Flat;
        FlatAppearance.BorderSize = 0;
        SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
    }

    protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); hover = true; Invalidate(); }
    protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); hover = false; Invalidate(); }

    protected override void OnClick(EventArgs e)
    {
        base.OnClick(e);
        var window = FindForm() as RelayWindow;
        if (window == null) return;
        switch (action)
        {
            case RelayChromeAction.Close: window.Close(); break;
            case RelayChromeAction.Minimize: window.WindowState = FormWindowState.Minimized; break;
            case RelayChromeAction.Maximize: window.ToggleMaximize(); break;
        }
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        if (Width < 6 || Height < 6) return;
        var g = e.Graphics;
        RelayButton.PaintSurface(this, g, Color.Empty);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        float scale = Math.Min(g.DpiX / 96f, Height / 25f);
        bool warm = action == RelayChromeAction.Close && hover;
        Color ink = SystemInformation.HighContrast ? SystemColors.ControlText : warm ? Color.White : ColorTranslator.FromHtml("#315B43");
        if (hover && !SystemInformation.HighContrast)
            using (var outline = RelayButton.Outline(new RectangleF(2, 1, Width - 4, Height - 2), 8 * scale))
            using (var fill = new SolidBrush(ColorTranslator.FromHtml(warm ? "#C94A4A" : "#DFE9DC")))
                g.FillPath(fill, outline);
        float x = Width / 2f, y = Height / 2f, side = 4.5f * scale;
        using (var pen = new Pen(ink, 1.35f * scale) { StartCap = LineCap.Round, EndCap = LineCap.Round })
        {
            switch (action)
            {
                case RelayChromeAction.Minimize: g.DrawLine(pen, x - side, y, x + side, y); break;
                case RelayChromeAction.Close:
                    g.DrawLine(pen, x - side, y - side, x + side, y + side);
                    g.DrawLine(pen, x - side, y + side, x + side, y - side);
                    break;
                case RelayChromeAction.Maximize:
                    var window = FindForm();
                    if (window != null && window.WindowState == FormWindowState.Maximized)
                    {
                        g.DrawRectangle(pen, x - side, y - side + 3 * scale, 2 * side - 3 * scale, 2 * side - 3 * scale);
                        g.DrawLines(pen, new[] { new PointF(x - side + 3 * scale, y - side + scale), new PointF(x - side + 3 * scale, y - side), new PointF(x + side, y - side), new PointF(x + side, y + side - 3 * scale), new PointF(x + side - scale, y + side - 3 * scale) });
                    }
                    else g.DrawRectangle(pen, x - side, y - side, 2 * side, 2 * side);
                    break;
            }
        }
    }
}
