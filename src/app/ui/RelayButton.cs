using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

public enum RelayButtonTone { Neutral, Primary, Soft, Quiet, Destructive }

public class RelayButton : Button
{
    private bool hovered;
    private bool pressed;
    private RelayButtonTone tone;
    public Color SurfaceColor { get; set; }
    public float CornerRadius { get; set; }

    public RelayButtonTone Tone
    {
        get { return tone; }
        set { tone = value; Invalidate(); }
    }

    public RelayButton()
    {
        CornerRadius = 9;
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
        bool focusRing = Focused && ShowFocusCues;
        float penWidth = focusRing && Tone != RelayButtonTone.Primary ? 1.5f * scale : scale;
        string borderHex = focusRing ? (Tone == RelayButtonTone.Primary ? "#163322" : "#315B43") : edge;
        using (var outline = Outline(rect, CornerRadius * scale))
        using (var brush = new SolidBrush(ColorOf(fill)))
        using (var pen = new Pen(ColorOf(borderHex), penWidth))
        {
            g.FillPath(brush, outline);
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

public sealed class RelayField : Panel
{
    private readonly TextBox textbox;
    public float LayoutScale { get; set; }

    public RelayField(TextBox input)
    {
        LayoutScale = 1;
        textbox = input;
        TabIndex = input.TabIndex;
        input.TabIndex = 0;
        input.BorderStyle = BorderStyle.None;
        input.BackColor = ColorTranslator.FromHtml("#FAFBF5");
        Controls.Add(input);
        SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        input.Enter += delegate { Invalidate(); };
        input.Leave += delegate { Invalidate(); };
        input.EnabledChanged += delegate { Invalidate(); };
        MouseDown += delegate { input.Focus(); };
    }

    protected override void OnLayout(LayoutEventArgs e)
    {
        base.OnLayout(e);
        if (textbox == null) return;
        if (!textbox.Font.Equals(Font)) textbox.Font = Font;
        int inset = (int)Math.Round(12 * LayoutScale);
        textbox.SetBounds(inset, Math.Max(0, (ClientSize.Height - textbox.PreferredHeight) / 2),
            Math.Max(1, ClientSize.Width - inset * 2), textbox.PreferredHeight);
    }

    protected override void OnPaintBackground(PaintEventArgs e)
    {
        base.OnPaintBackground(e);
        if (Width < 4 || Height < 4) return;
        var g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        Color outline = SystemInformation.HighContrast ? SystemColors.WindowText :
            ColorTranslator.FromHtml(textbox.Focused ? "#315B43" : "#C8D4C2");
        using (var path = RelayButton.Outline(new RectangleF(1, 1, Width - 3, Height - 3), 8 * LayoutScale))
        using (var fill = new SolidBrush(SystemInformation.HighContrast ? SystemColors.Window : textbox.BackColor))
        using (var edge = new Pen(outline, Math.Max(1f, LayoutScale)))
        {
            g.FillPath(fill, path);
            g.DrawPath(edge, path);
        }
    }
}

public sealed class RelayFocusBar : Control
{
    private int value;
    public float LayoutScale { get; set; }
    public int Value
    {
        get { return value; }
        set { this.value = Math.Max(0, Math.Min(100, value)); AccessibleDescription = this.value + "%"; Invalidate(); }
    }

    public RelayFocusBar()
    {
        LayoutScale = 1;
        AccessibleRole = AccessibleRole.ProgressBar;
        AccessibleName = "Estimated focus progress";
        SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        float h = Math.Min(Height, 6 * LayoutScale);
        if (h <= 0 || Width <= 0) return;
        var g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        var track = new RectangleF(0, (Height - h) / 2f, Width, h);
        using (var shape = RelayButton.Outline(track, h / 2))
        using (var rail = new SolidBrush(ColorTranslator.FromHtml("#DCE4D5")))
        using (var fill = new SolidBrush(ColorTranslator.FromHtml("#315B43")))
        {
            g.FillPath(rail, shape);
            if (value == 0) return;
            track.Width = Width * value / 100f;
            using (var part = RelayButton.Outline(track, h / 2)) g.FillPath(fill, part);
        }
    }
}

public sealed class RelayStatusBadge : Label
{
    private string caption = "";
    private bool active;
    private bool opensSettings;
    public string Caption { get { return caption; } set { caption = value; Invalidate(); } }
    public bool Active { get { return active; } set { active = value; Invalidate(); } }
    public bool OpensSettings
    {
        get { return opensSettings; }
        set
        {
            opensSettings = value;
            SetStyle(ControlStyles.Selectable, value);
            TabStop = value;
            Cursor = value ? Cursors.Hand : Cursors.Default;
            AccessibleRole = value ? AccessibleRole.PushButton : AccessibleRole.StaticText;
            AccessibleName = value ? caption + ". Open Settings" : null;
            Invalidate();
        }
    }

    protected override bool IsInputKey(Keys keyData)
    {
        return (OpensSettings && (keyData == Keys.Enter || keyData == Keys.Space)) || base.IsInputKey(keyData);
    }

    protected override void OnKeyDown(KeyEventArgs e)
    {
        if (OpensSettings && (e.KeyData == Keys.Enter || e.KeyData == Keys.Space))
        {
            e.Handled = true;
            e.SuppressKeyPress = true;
            OnClick(EventArgs.Empty);
            return;
        }
        base.OnKeyDown(e);
    }

    protected override void OnGotFocus(EventArgs e) { base.OnGotFocus(e); Invalidate(); }
    protected override void OnLostFocus(EventArgs e) { base.OnLostFocus(e); Invalidate(); }

    protected override void OnPaint(PaintEventArgs e)
    {
        if (SystemInformation.HighContrast) { base.OnPaint(e); return; }
        var g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        float dpi = g.DpiX / 96f;
        Color ink = ColorTranslator.FromHtml(Active ? "#315B43" : "#70501D");
        Color paper = ColorTranslator.FromHtml(Active ? "#DFECDD" : "#F4E9CD");
        var flags = TextFormatFlags.SingleLine | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPrefix | TextFormatFlags.EndEllipsis;
        float h = Math.Min(Height, Math.Max(Font.Height + 10 * dpi, 25 * dpi));
        int inset = (int)Math.Ceiling(24 * dpi);
        int width = Math.Min(Width, TextRenderer.MeasureText(g, caption, Font).Width + inset + (int)(12 * dpi));
        if (width < 2 || h < 2) return;
        using (var outline = RelayButton.Outline(new RectangleF(0, 0, width, h), h / 2))
        using (var fill = new SolidBrush(paper))
        using (var dot = new SolidBrush(ink))
        {
            g.FillPath(fill, outline);
            g.FillEllipse(dot, 10 * dpi, (h - 6 * dpi) / 2, 6 * dpi, 6 * dpi);
            if (OpensSettings && Focused && ShowFocusCues)
                using (var focusRing = new Pen(ink, dpi)) g.DrawPath(focusRing, outline);
        }
        TextRenderer.DrawText(g, caption, Font, new Rectangle(inset, 0, Math.Max(1, width - inset - 3), (int)h), ink, flags);
    }
}

public sealed class RelaySegmentedPages : TableLayoutPanel
{
    private sealed class SegmentButton : RelayButton
    {
        public override Size GetPreferredSize(Size proposedSize)
        {
            var label = TextRenderer.MeasureText(Text, Font);
            return new Size(label.Width + Font.Height, label.Height + Font.Height / 2);
        }
    }

    private readonly Panel viewport = new Panel();
    private readonly RelayButton[] segments;
    private readonly Control[] pages;
    private int selectedIndex = -1;

    public Control[] TabPages { get { return pages; } }

    public int SelectedIndex
    {
        get { return selectedIndex; }
        set
        {
            if (value < 0 || value >= pages.Length || value == selectedIndex) return;
            selectedIndex = value;
            for (int i = 0; i < pages.Length; i++)
            {
                pages[i].Visible = i == value;
                segments[i].Tone = i == value ? RelayButtonTone.Primary : RelayButtonTone.Quiet;
                segments[i].AccessibleDescription = i == value ? "Selected" : "";
            }
        }
    }

    public RelaySegmentedPages(string[] names, Control[] content) : this(names, content, false) { }

    public RelaySegmentedPages(string[] names, Control[] content, bool wrapTabs)
    {
        pages = content;
        segments = new RelayButton[pages.Length];
        ColumnCount = 1;
        RowCount = 2;
        RowStyles.Add(new RowStyle(SizeType.AutoSize));
        RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        var bar = new FlowLayoutPanel { Dock = DockStyle.Fill, AutoSize = true, WrapContents = wrapTabs };
        Controls.Add(bar, 0, 0);
        viewport.Dock = DockStyle.Fill;
        viewport.Margin = new Padding(0, 4, 0, 0);
        Controls.Add(viewport, 0, 1);
        for (int i = 0; i < pages.Length; i++)
        {
            int index = i;
            var segment = new SegmentButton { Text = names[i], AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink, CornerRadius = 15, Margin = new Padding(0, 0, 5, 4) };
            segment.Click += delegate { SelectedIndex = index; };
            segments[i] = segment;
            bar.Controls.Add(segment);
            pages[i].Dock = DockStyle.Fill;
            viewport.Controls.Add(pages[i]);
        }
        SelectedIndex = 0;
    }
}

public sealed class RelayReviewText : TextBox
{
    private bool updateQueued;

    public RelayReviewText()
    {
        BorderStyle = BorderStyle.None;
        Multiline = true;
    }

    protected override void OnTextChanged(EventArgs e) { base.OnTextChanged(e); QueueScrollbarUpdate(); }
    protected override void OnSizeChanged(EventArgs e) { base.OnSizeChanged(e); QueueScrollbarUpdate(); }
    protected override void OnFontChanged(EventArgs e) { base.OnFontChanged(e); QueueScrollbarUpdate(); }
    protected override void OnHandleCreated(EventArgs e)
    {
        base.OnHandleCreated(e);
        QueueScrollbarUpdate();
    }

    private void QueueScrollbarUpdate()
    {
        if (!IsHandleCreated || IsDisposed || updateQueued) return;
        updateQueued = true;
        // Changing ScrollBars recreates the native Edit window. Wait for the
        // current handle creation, layout, or text event to finish first.
        BeginInvoke((MethodInvoker)delegate
        {
            updateQueued = false;
            UpdateScrollbar();
        });
    }

    private void UpdateScrollbar()
    {
        if (!IsHandleCreated || IsDisposed || Width <= 4 || Height <= 4) return;
        var flags = TextFormatFlags.TextBoxControl | TextFormatFlags.WordBreak | TextFormatFlags.NoPrefix;
        int height = TextRenderer.MeasureText(Text, Font, new Size(Width - 4, int.MaxValue), flags).Height;
        var next = height > ClientSize.Height ? ScrollBars.Vertical : ScrollBars.None;
        if (next == ScrollBars) return;
        int first = SelectionStart, length = SelectionLength;
        ScrollBars = next;
        Select(first, length);
        if (Focused) ScrollToCaret();
    }
}

public sealed class RelayPicker : Button
{
    private readonly System.Collections.Generic.List<object> items = new System.Collections.Generic.List<object>();
    private int selectedIndex = -1;
    public System.Collections.Generic.List<object> Items { get { return items; } }
    public string DisplayMember { get; set; }
    public event EventHandler SelectedIndexChanged;

    public RelayPicker()
    {
        FlatStyle = FlatStyle.Flat;
        Cursor = Cursors.Hand;
        AccessibleRole = AccessibleRole.ComboBox;
        SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
    }

    public int SelectedIndex
    {
        get { return selectedIndex; }
        set
        {
            if (value == selectedIndex || value < -1 || value >= items.Count) return;
            selectedIndex = value;
            AccessibleDescription = ItemText(SelectedItem);
            Invalidate();
            var changed = SelectedIndexChanged;
            if (changed != null) changed(this, EventArgs.Empty);
        }
    }

    public object SelectedItem { get { return selectedIndex >= 0 ? items[selectedIndex] : null; } }

    private string ItemText(object item)
    {
        if (item == null) return "Choose a model";
        // PowerShell supplies PSObject properties through its type descriptor.
        var member = string.IsNullOrEmpty(DisplayMember) ? null : System.ComponentModel.TypeDescriptor.GetProperties(item)[DisplayMember];
        return member == null ? Convert.ToString(item) : Convert.ToString(member.GetValue(item));
    }

    public override Size GetPreferredSize(Size proposedSize)
    {
        return new Size(120, Font.Height + 12);
    }

    protected override void OnClick(EventArgs e)
    {
        base.OnClick(e);
        if (items.Count == 0) return;
        var menu = new ContextMenuStrip { Font = Font };
        menu.Closed += delegate { menu.Dispose(); };
        menu.MinimumSize = new Size(Width, 0);
        for (int i = 0; i < items.Count; i++)
        {
            int index = i;
            var choice = new ToolStripMenuItem(ItemText(items[i])) { Checked = i == selectedIndex };
            choice.Click += delegate { SelectedIndex = index; };
            menu.Items.Add(choice);
        }
        menu.Show(this, new Point(0, Height));
        if (selectedIndex >= 0) menu.Items[selectedIndex].Select();
    }

    protected override bool IsInputKey(Keys keyData)
    {
        var key = keyData & Keys.KeyCode;
        return key == Keys.Up || key == Keys.Down || base.IsInputKey(keyData);
    }

    protected override void OnKeyDown(KeyEventArgs e)
    {
        if (e.KeyCode == Keys.F4 || (e.Alt && e.KeyCode == Keys.Down))
        {
            OnClick(EventArgs.Empty); e.Handled = true;
        }
        else if (e.KeyCode == Keys.Up || e.KeyCode == Keys.Down)
        {
            SelectedIndex = selectedIndex + (e.KeyCode == Keys.Up ? -1 : 1);
            e.Handled = true;
        }
        base.OnKeyDown(e);
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        if (Width < 4 || Height < 4) return;
        RelayButton.PaintSurface(this, e.Graphics, Color.Empty);
        var g = e.Graphics;
        float scale = g.DpiX / 96f;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        var bounds = new RectangleF(1, 1, Width - 3, Height - 3);
        Color ink = SystemInformation.HighContrast ? SystemColors.WindowText : ColorTranslator.FromHtml(Enabled ? "#234835" : "#627466");
        Color edge = SystemInformation.HighContrast || (Focused && ShowFocusCues) ? ink : ColorTranslator.FromHtml("#C8D4C2");
        Color surface = SystemInformation.HighContrast ? SystemColors.Window : Color.White;
        using (var shape = RelayButton.Outline(bounds, 8 * scale))
        using (var paper = new SolidBrush(surface))
        using (var pen = new Pen(edge, scale))
        {
            g.FillPath(paper, shape);
            g.DrawPath(pen, shape);
        }
        int inset = (int)Math.Ceiling(10 * scale);
        TextRenderer.DrawText(g, ItemText(SelectedItem), Font, new Rectangle(inset, 0, Math.Max(1, Width - inset * 3), Height), ink,
            TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix);
        using (var pen = new Pen(ink, 1.4f * scale))
        {
            float x = Width - 14 * scale, y = Height / 2f;
            g.DrawLines(pen, new[] { new PointF(x - 4 * scale, y - 2 * scale), new PointF(x, y + 2 * scale), new PointF(x + 4 * scale, y - 2 * scale) });
        }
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
