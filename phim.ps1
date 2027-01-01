# Test ban phim - May tinh Tuan Duong
# Chay: irm https://tuanduongpc.com/i/phim | iex
# Khong tai, khong cai gi. Tat cua so la xong.
& {
$code = @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Windows.Forms;
namespace TuanDuong {
  public class Phim { public string Ten; public RectangleF O; public int Ma; public int Lan; public bool Giu; public bool Dup; public int Nha; }
  public class TestPhim : Form, IMessageFilter {
    const float U = 42f; const float L = 14f; const float T = 58f;
    readonly List<Phim> ds = new List<Phim>(); readonly Dictionary<int, Phim> tra = new Dictionary<int, Phim>();
    readonly Button lai = new Button(); string cuoi = "Bam lan luot tung phim";
    readonly Font nho = new Font("Segoe UI", 8.5f); readonly Font to = new Font("Segoe UI", 12f);
    void Hang(float x, float y, string s) {
      // ten:ma quet (hex, e = phim mo rong):do rong; _so = khoang trong
      foreach (string p in s.Split(' ')) {
        if (p[0] == '_') { x += float.Parse(p.Substring(1), System.Globalization.CultureInfo.InvariantCulture); continue; }
        string[] a = p.Split('|'); float w = a.Length > 2 ? float.Parse(a[2], System.Globalization.CultureInfo.InvariantCulture) : 1f; float h = a.Length > 3 ? float.Parse(a[3]) : 1f;
        bool e = a[1][0] == 'x'; int ma = Convert.ToInt32(e ? a[1].Substring(1) : a[1], 16) | (e ? 256 : 0);
        Phim k = new Phim(); k.Ten = a[0].Replace('~', ' '); k.Ma = ma; k.O = new RectangleF(L + x * U, T + y * U, w * U - 4, h * U - 4); ds.Add(k); tra[ma] = k; x += w;
      }
    }
    public TestPhim() {
      Text = "Test ban phim - May tinh Tuan Duong"; AutoScaleMode = AutoScaleMode.None; FormBorderStyle = FormBorderStyle.FixedSingle; MaximizeBox = false;
      StartPosition = FormStartPosition.CenterScreen; BackColor = Color.FromArgb(32, 34, 38); ClientSize = new Size((int)(L * 2 + 22.5f * U), (int)(T + 6.5f * U + 36)); TopMost = true;
      SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint, true);
      Hang(0, 0, "Esc|01 _1 F1|3B F2|3C F3|3D F4|3E _0.5 F5|3F F6|40 F7|41 F8|42 _0.5 F9|43 F10|44 F11|57 F12|58 _0.25 PrtSc|x37 ScrLk|46 Pause|45");
      Hang(0, 1.5f, "`|29 1|02 2|03 3|04 4|05 5|06 6|07 7|08 8|09 9|0A 0|0B -|0C =|0D Backspace|0E|2 _0.25 Ins|x52 Home|x47 PgUp|x49 _0.25 Num|x45 /|x35 *|37 -|4A");
      Hang(0, 2.5f, "Tab|0F|1.5 Q|10 W|11 E|12 R|13 T|14 Y|15 U|16 I|17 O|18 P|19 [|1A ]|1B \\|2B|1.5 _0.25 Del|x53 End|x4F PgDn|x51 _0.25 7|47 8|48 9|49 +|4E|1|2");
      Hang(0, 3.5f, "Caps|3A|1.75 A|1E S|1F D|20 F|21 G|22 H|23 J|24 K|25 L|26 ;|27 '|28 Enter|1C|2.25 _3.5 4|4B 5|4C 6|4D");
      Hang(0, 4.5f, "Shift|2A|2.25 Z|2C X|2D C|2E V|2F B|30 N|31 M|32 ,|33 .|34 /|35 Shift|36|2.75 _1.25 Len|x48 _1.25 1|4F 2|50 3|51 Enter|x1C|1|2");
      Hang(0, 5.5f, "Ctrl|1D|1.25 Win|x5B|1.25 Alt|38|1.25 Space|39|6.25 Alt|x38|1.25 Win|x5C|1.25 Menu|x5D|1.25 Ctrl|x1D|1.25 _0.25 Trai|x4B Xuong|x50 Phai|x4D _0.25 0|52|2 .|53");
      tra[0x54] = tra[256 | 0x37]; tra[256 | 0x46] = tra[0x45]; tra[256 | 0x36] = tra[0x36];
      lai.Text = "Lam lai"; lai.FlatStyle = FlatStyle.Flat; lai.ForeColor = Color.White; lai.TabStop = false; lai.Font = nho; lai.SetBounds(ClientSize.Width - 104, 14, 90, 30);
      lai.Click += delegate { foreach (Phim k in ds) { k.Lan = 0; k.Giu = false; k.Dup = false; } cuoi = "Bam lan luot tung phim"; Invalidate(); }; Controls.Add(lai);
      Deactivate += delegate { foreach (Phim k in ds) k.Giu = false; Invalidate(); };
      Shown += delegate { Activate(); };
      Application.AddMessageFilter(this); FormClosed += delegate { Application.RemoveMessageFilter(this); };
    }
    public bool PreFilterMessage(ref Message m) {
      if (m.Msg < 0x100 || m.Msg > 0x109) return false;
      if (m.Msg == 0x100 || m.Msg == 0x101 || m.Msg == 0x104 || m.Msg == 0x105) {
        long l = m.LParam.ToInt64(); int ma = (int)((l >> 16) & 0x1FF); Phim k;
        // Ma quet 0 la phim do bo go tieng Viet tu gui, bo qua
        if ((ma & 0xFF) != 0) {
          bool xuong = m.Msg == 0x100 || m.Msg == 0x104; int gio = Environment.TickCount;
          if (tra.TryGetValue(ma, out k)) {
            if (xuong) { if (!k.Giu) { if (k.Lan > 0 && gio - k.Nha < 40) k.Dup = true; k.Lan++; k.Giu = true; } }
            else { if (!k.Giu && k.Ma == (256 | 0x37)) k.Lan++; k.Giu = false; k.Nha = gio; }
            cuoi = k.Ten + "  x" + k.Lan + (k.Dup ? "  - NHAY DUP" : "");
          } else if (xuong) cuoi = "Phim khac: " + (Keys)(int)m.WParam.ToInt64() + "  (ma " + ma.ToString("X") + ")";
          Invalidate();
        }
      }
      return true;
    }
    protected override void OnPaint(PaintEventArgs e) {
      Graphics g = e.Graphics; g.TextRenderingHint = System.Drawing.Text.TextRenderingHint.ClearTypeGridFit; int xong = 0;
      using (StringFormat f = new StringFormat()) {
        f.Alignment = StringAlignment.Center; f.LineAlignment = StringAlignment.Center; f.FormatFlags = StringFormatFlags.NoWrap;
        foreach (Phim k in ds) {
          if (k.Lan > 0) xong++;
          Color c = k.Giu ? Color.FromArgb(255, 170, 0) : k.Dup ? Color.FromArgb(215, 50, 50) : k.Lan > 0 ? Color.FromArgb(40, 160, 80) : Color.FromArgb(74, 78, 86);
          using (SolidBrush b = new SolidBrush(c)) g.FillRectangle(b, k.O);
          g.DrawString(k.Ten, nho, Brushes.White, k.O, f);
        }
      }
      g.DrawString(cuoi, to, Brushes.White, L, 16); g.DrawString(xong + "/" + ds.Count, to, Brushes.White, ClientSize.Width - 190, 16);
      g.DrawString("Xanh = tot    Vang = dang giu / ket    Do = nhay dup    |    Tat bo go tieng Viet khi test", nho, Brushes.Silver, L, T + 6.5f * U + 10);
    }
    public static void Mo() { Application.EnableVisualStyles(); using (TestPhim f = new TestPhim()) f.ShowDialog(); }
  }
}
'@
try {
    if (-not ('TuanDuong.TestPhim' -as [type])) { Add-Type -TypeDefinition $code -ReferencedAssemblies System.Windows.Forms, System.Drawing -ErrorAction Stop }
    [TuanDuong.TestPhim]::Mo()
} catch { Write-Host "Khong mo duoc bang test phim: $($_.Exception.Message)" -ForegroundColor Red; $null = Read-Host 'Enter de tat' }
}
