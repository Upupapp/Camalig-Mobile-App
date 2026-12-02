using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;

public class Tile { public string Glyph; public string Label; public string Sub; public Color Bg; }

public class PosterSpec
{
    public string OutPath;
    public string Chip;            // pill under the seal, e.g. "DOKYU"
    public string Lead;            // first title line, accent colour (may be empty)
    public string Title;           // rest of the title, navy
    public bool HeroLead;          // home: italic green lead + huge title
    public string Subtitle;
    public Tile[] Tiles;
    public string CardGlyph, CardBold, CardText;
    public Color Accent;           // lead line + card icon colour
    public Color CardBg;
}

public class EventSpec
{
    public string OutPath;
    public string Category;   // chip, e.g. "KALUSUGAN"
    public string Title;
    public string Tagline;
    public string Venue;
    public string Glyph;
    public Color Accent;
}

public static class PosterTool
{
    public static readonly Color Navy = C("0C3B2E"), Navy700 = C("175541"), Navy950 = C("072820");
    public static readonly Color Blue = C("6D9773"), BlueFill = C("4A7551"), Cloud = C("EEF5EF");
    public static readonly Color Gold = C("FFBA00"), Gold200 = C("FFE397"), Green = C("16865B"), Red = C("D93636");
    public static readonly Color Soft = C("F7FAF7"), Slate600 = C("475569"), Slate500 = C("64748B");

    public static Color C(string hex) { int n = Convert.ToInt32(hex, 16); return Color.FromArgb(255, (n >> 16) & 255, (n >> 8) & 255, n & 255); }
    static Color A(Color c, int a) { return Color.FromArgb(a, c.R, c.G, c.B); }

    static GraphicsPath Round(RectangleF r, float rad)
    {
        var p = new GraphicsPath(); float d = rad * 2;
        p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure(); return p;
    }

    static void Shadow(Graphics g, RectangleF r, float rad, int strength)
    {
        for (int i = 10; i >= 1; i--)
        {
            var rr = new RectangleF(r.X - i, r.Y - i + 8, r.Width + 2 * i, r.Height + 2 * i);
            using (var p = Round(rr, rad + i)) using (var b = new SolidBrush(A(Navy, strength / i))) g.FillPath(b, p);
        }
    }

    static void Text(Graphics g, string s, Font f, Color c, RectangleF r, StringAlignment h = StringAlignment.Center, StringAlignment v = StringAlignment.Near)
    {
        using (var b = new SolidBrush(c)) using (var sf = new StringFormat { Alignment = h, LineAlignment = v })
            g.DrawString(s, f, b, r, sf);
    }

    static void Spaced(Graphics g, string s, Font f, Color c, float cx, float y, float tracking)
    {
        // Letter-spaced, centred single line.
        float total = 0; var widths = new float[s.Length];
        using (var sf = StringFormat.GenericTypographic)
        {
            sf.FormatFlags |= StringFormatFlags.MeasureTrailingSpaces;
            for (int i = 0; i < s.Length; i++) { widths[i] = g.MeasureString(s[i].ToString(), f, 1000, sf).Width; total += widths[i] + (i < s.Length - 1 ? tracking : 0); }
            float x = cx - total / 2;
            using (var b = new SolidBrush(c))
                for (int i = 0; i < s.Length; i++) { g.DrawString(s[i].ToString(), f, b, x, y, sf); x += widths[i] + tracking; }
        }
    }

    static string[] SplitLabel(Graphics g, string s, Font f, float width)
    {
        if (g.MeasureString(s, f).Width <= width) return new[] { s };
        var words = s.Split(' ');
        string[] best = null; float bestWorst = float.MaxValue;
        for (int i = 1; i < words.Length; i++)
        {
            var a = string.Join(" ", words, 0, i); var b = string.Join(" ", words, i, words.Length - i);
            float worst = Math.Max(g.MeasureString(a, f).Width, g.MeasureString(b, f).Width);
            if (worst < bestWorst) { bestWorst = worst; best = new[] { a, b }; }
        }
        return best ?? new[] { s };
    }

    static void Glyph(Graphics g, string glyph, float size, Color c, RectangleF r)
    {
        using (var f = new Font("Segoe Fluent Icons", size, GraphicsUnit.Pixel))
            Text(g, glyph, f, c, r, StringAlignment.Center, StringAlignment.Center);
    }

    /// An event poster, 1080 x 1350 (4:5). No date on it: the app shows the
    /// event's date and time beside the poster.
    public static void RenderEvent(EventSpec s, string sealPath)
    {
        const int W = 1080, H = 1350;
        using (var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (var g = Graphics.FromImage(bmp))
        using (var seal = new Bitmap(sealPath))
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;

            using (var b = new LinearGradientBrush(new Rectangle(0, 0, W, H), Navy950, Navy700, 90f)) g.FillRectangle(b, 0, 0, W, H);

            // Header: seal, city name, category chip.
            g.FillEllipse(Brushes.White, 56, 48, 128, 128);
            g.DrawImage(seal, new RectangleF(62, 54, 116, 116));
            using (var f = new Font("Segoe UI", 34, FontStyle.Bold, GraphicsUnit.Pixel))
                Text(g, "BAYAN NG CAMALIG", f, Color.White, new RectangleF(204, 70, 600, 46), StringAlignment.Near);
            using (var f = new Font("Segoe UI", 24, FontStyle.Regular, GraphicsUnit.Pixel))
                Text(g, "Albay  ·  Mga Kaganapan", f, Gold200, new RectangleF(206, 118, 600, 36), StringAlignment.Near);
            using (var f = new Font("Segoe UI", 22, FontStyle.Bold, GraphicsUnit.Pixel))
            {
                float cw = g.MeasureString(s.Category, f).Width + 44 + s.Category.Length * 2;
                var r = new RectangleF(W - 56 - cw, 88, cw, 48);
                using (var p = Round(r, 24)) using (var b = new SolidBrush(Gold)) g.FillPath(b, p);
                Spaced(g, s.Category, f, Navy950, r.X + r.Width / 2, r.Y + 10, 2f);
            }

            // The emblem: the category's icon in a ringed disc.
            var c = new PointF(W / 2f, 520);
            for (int i = 4; i >= 1; i--)
            {
                float rr = 200 + i * 46;
                using (var b = new SolidBrush(A(s.Accent, 22 - i * 4))) g.FillEllipse(b, c.X - rr, c.Y - rr, 2 * rr, 2 * rr);
            }
            using (var pen = new Pen(A(Gold, 180), 4)) g.DrawEllipse(pen, c.X - 214, c.Y - 214, 428, 428);
            using (var b = new SolidBrush(s.Accent)) g.FillEllipse(b, c.X - 200, c.Y - 200, 400, 400);
            Glyph(g, s.Glyph, 200, Color.White, new RectangleF(c.X - 200, c.Y - 200, 400, 400));

            // Title, tagline, venue.
            float y = 800;
            using (var f = new Font("Segoe UI", 70, FontStyle.Bold, GraphicsUnit.Pixel))
            {
                var lines = SplitLabel(g, s.Title, f, W - 120);
                float line = f.GetHeight(g);
                foreach (var l in lines) { Text(g, l, f, Color.White, new RectangleF(0, y, W, line + 10)); y += line; }
            }
            y += 14;
            using (var f = new Font("Segoe UI", 32, FontStyle.Italic, GraphicsUnit.Pixel))
                Text(g, s.Tagline, f, Gold200, new RectangleF(60, y, W - 120, 50));
            y += 78;
            using (var f = new Font("Segoe UI", 30, FontStyle.Bold, GraphicsUnit.Pixel))
            {
                float tw = g.MeasureString(s.Venue, f).Width, iw = 44;
                float x = (W - (tw + iw)) / 2;
                Glyph(g, "", 34, Gold, new RectangleF(x, y - 2, iw, 46));
                Text(g, s.Venue, f, Color.White, new RectangleF(x + iw, y, tw + 10, 46), StringAlignment.Near);
            }
            y += 56;
            using (var f = new Font("Segoe UI", 24, FontStyle.Regular, GraphicsUnit.Pixel))
                Text(g, "Tingnan ang petsa at oras sa Camalig Mobile app.", f, C("CBD5E1"), new RectangleF(60, y, W - 120, 40));

            // Footer.
            using (var b = new SolidBrush(Gold)) g.FillRectangle(b, 0, H - 76, W, 6);
            using (var b = new SolidBrush(Navy950)) g.FillRectangle(b, 0, H - 70, W, 70);
            using (var f = new Font("Segoe UI", 22, FontStyle.Bold, GraphicsUnit.Pixel))
                Text(g, "Camalig Mobile  ·  The Heritage Town of Albay", f, Color.White, new RectangleF(0, H - 70, W, 70), StringAlignment.Center, StringAlignment.Center);

            bmp.Save(s.OutPath, s.OutPath.EndsWith(".jpg") ? ImageFormat.Jpeg : ImageFormat.Png);
        }
    }

    public static void Render(PosterSpec s, string sealPath)
    {
        const int W = 1024, H = 1536;
        using (var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (var g = Graphics.FromImage(bmp))
        using (var seal = new Bitmap(sealPath))
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;

            // Ground: Soft White into Cloud Blue.
            using (var b = new LinearGradientBrush(new Rectangle(0, 0, W, H), Soft, Cloud, 90f)) g.FillRectangle(b, 0, 0, W, H);

            // Header: navy with a curved lower edge, gold and blue ribbons under it.
            const float top = 0;
            Func<float, GraphicsPath> wave = off =>
            {
                var p = new GraphicsPath();
                p.AddLine(0, top, W, top);
                p.AddLine(W, top, W, 560 + off);
                p.AddBezier(W, 560 + off, 760, 690 + off, 300, 560 + off, 0, 650 + off);
                p.CloseFigure(); return p;
            };
            using (var p = wave(26)) using (var b = new SolidBrush(Blue)) g.FillPath(b, p);
            using (var p = wave(12)) using (var b = new SolidBrush(Gold)) g.FillPath(b, p);
            using (var p = wave(0)) using (var b = new LinearGradientBrush(new Rectangle(0, 0, W, 700), Navy950, Navy700, 90f)) g.FillPath(b, p);

            // Quiet concentric rings behind the seal.
            var sc = new PointF(W / 2f, 300);
            for (int i = 0; i < 5; i++)
            {
                float r = 230 + i * 70;
                using (var pen = new Pen(A(Color.White, 16 - i * 2), 2)) g.DrawEllipse(pen, sc.X - r, sc.Y - r, 2 * r, 2 * r);
            }

            // Kicker.
            using (var f = new Font("Segoe UI", 21, FontStyle.Bold, GraphicsUnit.Pixel))
                Spaced(g, "BAYAN NG CAMALIG  ·  ALBAY", f, Gold200, W / 2f, 44, 4.5f);

            // Seal on its white plate.
            float plate = 360, sd = 336;
            using (var b = new SolidBrush(A(Color.Black, 40))) g.FillEllipse(b, sc.X - plate / 2, sc.Y - plate / 2 + 10, plate, plate);
            g.FillEllipse(Brushes.White, sc.X - plate / 2, sc.Y - plate / 2, plate, plate);
            using (var pen = new Pen(Gold, 5)) g.DrawEllipse(pen, sc.X - plate / 2 + 2, sc.Y - plate / 2 + 2, plate - 4, plate - 4);
            g.DrawImage(seal, new RectangleF(sc.X - sd / 2, sc.Y - sd / 2, sd, sd));

            // Chip under the seal.
            using (var f = new Font("Segoe UI", 24, FontStyle.Bold, GraphicsUnit.Pixel))
            {
                var sz = g.MeasureString(s.Chip, f);
                float cw = sz.Width + 56 + s.Chip.Length * 3, ch = 50;
                var r = new RectangleF(W / 2f - cw / 2, 505, cw, ch);
                using (var p = Round(r, ch / 2)) using (var b = new SolidBrush(Gold)) g.FillPath(b, p);
                Spaced(g, s.Chip, f, Navy950, W / 2f, r.Y + 10, 3f);
            }

            // Title block.
            float y = 700;
            if (s.HeroLead)
            {
                using (var f = new Font("Segoe UI", 46, FontStyle.Bold | FontStyle.Italic, GraphicsUnit.Pixel))
                    Text(g, s.Lead, f, Green, new RectangleF(40, y, W - 80, 70));
                y += 62;
                using (var f = new Font("Segoe UI", 112, FontStyle.Bold, GraphicsUnit.Pixel))
                    Text(g, s.Title, f, Navy, new RectangleF(20, y, W - 40, 150));
                y += 160;
            }
            else
            {
                if (!string.IsNullOrEmpty(s.Lead))
                {
                    using (var f = new Font("Segoe UI", 68, FontStyle.Bold, GraphicsUnit.Pixel))
                        Text(g, s.Lead, f, s.Accent, new RectangleF(40, y, W - 80, 92));
                    y += 86;
                }
                using (var f = new Font("Segoe UI", 54, FontStyle.Bold, GraphicsUnit.Pixel))
                {
                    var r = new RectangleF(60, y, W - 120, 200);
                    Text(g, s.Title, f, Navy, r);
                    y += g.MeasureString(s.Title, f, (int)r.Width).Height + 14;
                }
            }
            using (var f = new Font("Segoe UI", 26, FontStyle.Regular, GraphicsUnit.Pixel))
            {
                if (s.HeroLead)
                {
                    // The subtitle as a navy pill.
                    var sz = g.MeasureString(s.Subtitle, f);
                    var r = new RectangleF(W / 2f - (sz.Width + 60) / 2, y, sz.Width + 60, 60);
                    using (var p = Round(r, 30)) using (var b = new SolidBrush(Navy)) g.FillPath(b, p);
                    Text(g, s.Subtitle, f, Color.White, r, StringAlignment.Center, StringAlignment.Center);
                }
                else Text(g, s.Subtitle, f, Slate600, new RectangleF(110, y, W - 220, 120));
            }

            // Tiles.
            float tw = 214, th = 206, gap = 22, tx = (W - (4 * tw + 3 * gap)) / 2, ty = 1066;
            for (int i = 0; i < 4; i++)
            {
                var t = s.Tiles[i];
                var r = new RectangleF(tx + i * (tw + gap), ty, tw, th);
                Shadow(g, r, 22, 26);
                using (var p = Round(r, 22)) g.FillPath(Brushes.White, p);
                // IsNullOrEmpty, not != null: PowerShell assigns $null to a .NET
                // string property as "".
                bool sub = !string.IsNullOrEmpty(t.Sub);
                float d = sub ? 76 : 86; var cr = new RectangleF(r.X + (tw - d) / 2, r.Y + (sub ? 16 : 22), d, d);
                using (var b = new SolidBrush(t.Bg)) g.FillEllipse(b, cr);
                Glyph(g, t.Glyph, sub ? 38 : 42, Color.White, cr);
                using (var f = new Font("Segoe UI", sub ? 20 : 21, FontStyle.Bold, GraphicsUnit.Pixel))
                {
                    // Measured, then placed: one-line and two-line labels share
                    // the same optical centre (above the subtitle, when there is one).
                    float lw = tw - 20, bandTop = r.Y + (sub ? 102 : 116), bandH = sub ? 62 : 72;
                    // Split by hand (one or two lines, balanced at a word break) and
                    // draw line by line: GDI+'s own wrapping places multi-line
                    // text inconsistently with its measurement.
                    var lines = SplitLabel(g, t.Label, f, lw);
                    float line = f.GetHeight(g), lh = lines.Length * line;
                    float ly = bandTop + (bandH - lh) / 2;
                    for (int li = 0; li < lines.Length; li++)
                        Text(g, lines[li], f, Navy, new RectangleF(r.X, ly + li * line, tw, line + 8));
                }
                if (sub)
                    using (var f = new Font("Segoe UI", 17, FontStyle.Regular, GraphicsUnit.Pixel))
                        Text(g, t.Sub, f, Slate500, new RectangleF(r.X + 10, r.Y + 166, tw - 20, 30));
            }

            // Message card.
            var card = new RectangleF(72, 1312, W - 144, 120);
            using (var p = Round(card, 24)) using (var b = new SolidBrush(s.CardBg)) g.FillPath(b, p);
            using (var p = Round(card, 24)) using (var pen = new Pen(A(s.Accent, 60), 2)) g.DrawPath(pen, p);
            var ic = new RectangleF(card.X + 26, card.Y + 22, 76, 76);
            using (var b = new SolidBrush(s.Accent)) g.FillEllipse(b, ic);
            Glyph(g, s.CardGlyph, 36, Color.White, ic);
            using (var f = new Font("Segoe UI", 25, FontStyle.Bold, GraphicsUnit.Pixel))
                Text(g, s.CardBold, f, Navy, new RectangleF(card.X + 124, card.Y + 22, card.Width - 150, 40), StringAlignment.Near);
            using (var f = new Font("Segoe UI", 21, FontStyle.Regular, GraphicsUnit.Pixel))
                Text(g, s.CardText, f, Slate600, new RectangleF(card.X + 124, card.Y + 60, card.Width - 150, 56), StringAlignment.Near);

            // Footer band.
            using (var b = new LinearGradientBrush(new Rectangle(0, 1462, W, 74), Navy, Navy700, 0f)) g.FillRectangle(b, 0, 1462, W, 74);
            using (var b = new SolidBrush(Gold)) g.FillRectangle(b, 0, 1456, W, 6);
            using (var f = new Font("Segoe UI", 22, FontStyle.Bold, GraphicsUnit.Pixel))
                Text(g, "Camalig Mobile  ·  The Heritage Town of Albay", f, Color.White, new RectangleF(0, 1462, W, 74), StringAlignment.Center, StringAlignment.Center);

            bmp.Save(s.OutPath, ImageFormat.Png);
        }
    }
}
