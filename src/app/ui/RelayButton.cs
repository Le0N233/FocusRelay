using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

public enum RelayButtonTone { Neutral, Primary, Soft, Quiet, Destructive }

public sealed class RelayButton : Button
{
    private bool hovered;
    private bool pressed;
    private RelayButtonTone tone;
    public Color SurfaceColor { get; set; }

    public RelayButtonTone Tone
    {
        get { return tone; }
        set { tone = value; Invalidate(); }
    }

    public RelayButton()
    {
        FlatStyle = FlatStyle.Flat;
        UseVisualStyleBackColor = false;
        SetStyle(ControlStyles.AllPaintingInWmPaint |
                 ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        Cursor = Cursors.Hand;
    }

    protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); hovered = true; Invalidate(); }
    protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); hovered = false; Invalidate(); }
    protected override void OnMouseDown(MouseEventArgs e) { base.OnMouseDown(e); pressed = e.Button == MouseButtons.Left; Invalidate(); }
    protected override void OnMouseUp(MouseEventArgs e) { base.OnMouseUp(e); pressed = false; Invalidate(); }
    protected override void OnMouseCaptureChanged(EventArgs e) { base.OnMouseCaptureChanged(e); if (!Capture) { pressed = false; Invalidate(); } }

    private static Color ColorOf(string hex) { return ColorTranslator.FromHtml(hex); }

    internal static void PaintSurface(Control control, Graphics graphics, Color surface)
    {
        // A buffered native control can be repainted without a painted parent
        // backdrop. Cover the whole rectangle before drawing rounded corners.
        if (surface.IsEmpty)
            surface = control.Parent == null ? SystemColors.Control : control.Parent.BackColor;
        using (var brush = new SolidBrush(surface))
            graphics.FillRectangle(brush, control.ClientRectangle);
    }

    internal static GraphicsPath Outline(RectangleF rect, float radius)
    {
        float d = Math.Min(radius * 2f, Math.Min(rect.Width, rect.Height));
        var path = new GraphicsPath();
        path.AddArc(rect.Left, rect.Top, d, d, 180, 90);
        path.AddArc(rect.Right - d, rect.Top, d, d, 270, 90);
        path.AddArc(rect.Right - d, rect.Bottom - d, d, d, 0, 90);
        path.AddArc(rect.Left, rect.Bottom - d, d, d, 90, 90);
        path.CloseFigure();
        return path;
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        if (SystemInformation.HighContrast) { base.OnPaint(e); return; }
        PaintSurface(this, e.Graphics, SurfaceColor);
        if (Width < 4 || Height < 4) return;
        var g = e.Graphics;
        float scale = g.DpiX / 96f;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        string fill = "#F9FAF4", edge = "#B9C8B6", ink = "#284937";
        switch (Tone)
        {
            case RelayButtonTone.Primary: fill = "#315B43"; edge = "#254932"; ink = "#FFFFFF"; break;
            case RelayButtonTone.Soft: fill = "#DFEAD6"; edge = "#AEBAA6"; break;
            case RelayButtonTone.Quiet: fill = "#F5F5EC"; edge = "#CED7CA"; break;
            case RelayButtonTone.Destructive: fill = "#FAF5EF"; edge = "#D5C2B6"; ink = "#7B4035"; break;
        }
        if (!Enabled) { fill = "#ECEFE8"; edge = "#D6DDD3"; ink = "#69786B"; }
        else if (hovered) { fill = Tone == RelayButtonTone.Primary ? "#254932" : "#E6EEE1"; }
        if (Enabled && pressed && hovered) fill = Tone == RelayButtonTone.Primary ? "#193C29" : "#D5E3CF";

        var rect = new RectangleF(1, 1, Width - 3, Height - 3);
        using (var outline = Outline(rect, 9 * scale))
        using (var brush = new SolidBrush(ColorOf(fill)))
        using (var pen = new Pen(ColorOf(edge), scale))
        {
            g.FillPath(brush, outline);
            g.DrawPath(pen, outline);
        }
        if (Focused && ShowFocusCues)
        {
            rect.Inflate(-3 * scale, -3 * scale);
            if (rect.Width > 1 && rect.Height > 1)
                using (var outline = Outline(rect, 7 * scale))
                using (var pen = new Pen(ColorOf(Tone == RelayButtonTone.Primary ? "#D2E6D1" : "#4E745A"), scale))
                    g.DrawPath(pen, outline);
        }
        var flags = TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter |
                    TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis;
        if (!ShowKeyboardCues) flags |= TextFormatFlags.HidePrefix;
        TextRenderer.DrawText(g, Text, Font, Rectangle.Inflate(ClientRectangle, -4, 0), ColorOf(ink), flags);
    }
}

public sealed class RelaySessionCard : CheckBox
{
    public string SessionDetails { get; set; }
    public string SessionSummary { get; set; }

    public RelaySessionCard()
    {
        SetStyle(ControlStyles.AllPaintingInWmPaint |
                 ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        Cursor = Cursors.Hand;
    }

    protected override void OnCheckedChanged(EventArgs e) { base.OnCheckedChanged(e); Invalidate(); }

    protected override void OnPaint(PaintEventArgs e)
    {
        if (SystemInformation.HighContrast) { base.OnPaint(e); return; }
        RelayButton.PaintSurface(this, e.Graphics, Color.Empty);
        if (Width < 4 || Height < 4) return;
        var g = e.Graphics;
        float scale = g.DpiX / 96f;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        var bounds = new RectangleF(1, 1, Width - 3, Height - 3);
        Color fill = ColorTranslator.FromHtml(Checked ? "#E4EEDF" : "#FBFCF7");
        Color edge = ColorTranslator.FromHtml(Focused && ShowFocusCues ? "#42674D" : Checked ? "#9FB69F" : "#CAD6C8");
        Color accent = ColorTranslator.FromHtml("#315B43");
        using (var outline = RelayButton.Outline(bounds, 11 * scale))
        using (var brush = new SolidBrush(fill))
        using (var pen = new Pen(edge, scale))
        {
            g.FillPath(brush, outline);
            g.DrawPath(pen, outline);
        }

        float side = 16 * scale;
        var mark = new RectangleF(14 * scale, (Height - side) / 2f, side, side);
        using (var shape = RelayButton.Outline(mark, 4 * scale))
        using (var pen = new Pen(accent, scale))
        using (var brush = new SolidBrush(accent))
        {
            if (Checked) g.FillPath(brush, shape);
            g.DrawPath(pen, shape);
        }
        if (Checked)
            using (var tick = new Pen(Color.White, 1.65f * scale))
                g.DrawLines(tick, new[] {
                    new PointF(mark.X + side * .24f, mark.Y + side * .52f),
                    new PointF(mark.X + side * .43f, mark.Y + side * .70f),
                    new PointF(mark.X + side * .77f, mark.Y + side * .32f)
                });

        int left = (int)Math.Ceiling(42 * scale);
        int width = Math.Max(1, Width - left - (int)(14 * scale));
        int line = TextRenderer.MeasureText(g, "Ag", Font).Height;
        int top = Math.Max(0, (Height - line * 2) / 2);
        const TextFormatFlags flags = TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix;
        using (var bold = new Font(Font, FontStyle.Bold))
            TextRenderer.DrawText(g, SessionDetails, bold, new Rectangle(left, top, width, line), accent, flags);
        TextRenderer.DrawText(g, SessionSummary, Font, new Rectangle(left, top + line, width, line),
                              ColorTranslator.FromHtml("#496052"), flags);
    }
}

public sealed class RelayReviewCard : TableLayoutPanel
{
    public RelayReviewCard()
    {
        SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
    }

    protected override void OnPaintBackground(PaintEventArgs e)
    {
        if (SystemInformation.HighContrast || Parent == null || Width < 4 || Height < 4)
        {
            base.OnPaintBackground(e);
            return;
        }
        var g = e.Graphics;
        float scale = g.DpiX / 96f;
        RelayButton.PaintSurface(this, g, Parent.BackColor);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        using (var outline = RelayButton.Outline(new RectangleF(1, 1, Width - 3, Height - 3), 12 * scale))
        using (var fill = new SolidBrush(BackColor))
        using (var edge = new Pen(Color.FromArgb(218, 230, 222), scale))
        {
            g.FillPath(fill, outline);
            g.DrawPath(edge, outline);
        }
    }
}

public sealed class RelayReviewTabs : TabControl
{
    public RelayReviewTabs()
    {
        DrawMode = TabDrawMode.OwnerDrawFixed;
        Padding = new Point(14, 5);
    }

    protected override void OnDrawItem(DrawItemEventArgs e)
    {
        if (e.Index < 0 || e.Index >= TabPages.Count) return;
        bool active = e.Index == SelectedIndex;
        var g = e.Graphics;
        var bounds = Rectangle.Inflate(e.Bounds, -1, -1);
        if (bounds.Width < 3 || bounds.Height < 3) return;
        var fillColor = SystemInformation.HighContrast
            ? (active ? SystemColors.Highlight : SystemColors.Control)
            : (active ? Color.FromArgb(214, 232, 220) : Color.FromArgb(234, 244, 237));
        var ink = SystemInformation.HighContrast
            ? (active ? SystemColors.HighlightText : SystemColors.ControlText)
            : Color.FromArgb(35, 72, 53);
        using (var backdrop = new SolidBrush(Parent == null ? BackColor : Parent.BackColor))
            g.FillRectangle(backdrop, e.Bounds);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        using (var shape = RelayButton.Outline(bounds, 7 * g.DpiX / 96f))
        using (var fill = new SolidBrush(fillColor)) g.FillPath(fill, shape);
        TextRenderer.DrawText(g, TabPages[e.Index].Text, Font, bounds, ink,
            TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPrefix);
        if (active && Focused && ShowFocusCues)
            ControlPaint.DrawFocusRectangle(g, Rectangle.Inflate(bounds, -3, -2), ink, fillColor);
    }
}

public sealed class RelayReviewChecklist : CheckedListBox
{
    protected override void OnDrawItem(DrawItemEventArgs e)
    {
        if (SystemInformation.HighContrast || e.Index < 0 || e.Index >= Items.Count)
        {
            base.OnDrawItem(e);
            return;
        }
        bool selected = (e.State & DrawItemState.Selected) != 0;
        var ink = Color.FromArgb(35, 72, 53);
        var paper = selected ? Color.FromArgb(225, 239, 230) : BackColor;
        var g = e.Graphics;
        float scale = g.DpiX / 96f;
        using (var brush = new SolidBrush(paper)) g.FillRectangle(brush, e.Bounds);
        float size = Math.Min(13 * scale, e.Bounds.Height - 3);
        var mark = new RectangleF(e.Bounds.X + 7 * scale, e.Bounds.Y + (e.Bounds.Height - size) / 2, size, size);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        using (var outline = RelayButton.Outline(mark, 3 * scale))
        using (var brush = new SolidBrush(ink))
        using (var border = new Pen(ink, scale))
        {
            if (GetItemChecked(e.Index)) g.FillPath(brush, outline);
            g.DrawPath(border, outline);
        }
        if (GetItemChecked(e.Index))
            using (var pen = new Pen(Color.White, 1.4f * scale))
                g.DrawLines(pen, new[] {
                    new PointF(mark.X + size * .23f, mark.Y + size * .52f),
                    new PointF(mark.X + size * .44f, mark.Y + size * .71f),
                    new PointF(mark.X + size * .79f, mark.Y + size * .32f)
                });
        var label = e.Bounds;
        int offset = (int)Math.Ceiling(27 * scale);
        label.X += offset;
        label.Width = Math.Max(1, label.Width - offset);
        TextRenderer.DrawText(g, GetItemText(Items[e.Index]), Font, label, ink,
            TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.NoPrefix);
        e.DrawFocusRectangle();
    }
}
