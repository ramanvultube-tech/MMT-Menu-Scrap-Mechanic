using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;
[assembly: System.Reflection.AssemblyTitle("MMT Menu")]
[assembly: System.Reflection.AssemblyProduct("MMT Menu")]
internal static class Launcher {
 [STAThread]
 private static void Main(string[] args) {
  string script = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "app", "ModMenu.ps1");
  if (args.Length == 1 && args[0] == "--check") { Environment.Exit(File.Exists(script) && File.Exists(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "app", "ApplyWorld.ps1")) ? 0 : 1); return; }
  try {
   if (!File.Exists(script)) throw new FileNotFoundException("The menu script is missing. Keep the app folder beside this executable.", script);
   string shell = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System), "WindowsPowerShell", "v1.0", "powershell.exe");
   ProcessStartInfo info = new ProcessStartInfo(shell, "-NoProfile -STA -ExecutionPolicy Bypass -File \"" + script + "\"");
   info.UseShellExecute = false;
   info.CreateNoWindow = true;
   info.WorkingDirectory = AppDomain.CurrentDomain.BaseDirectory;
   Process.Start(info);
  } catch (Exception ex) { MessageBox.Show(ex.Message, "MMT Menu", MessageBoxButtons.OK, MessageBoxIcon.Error); }
 }
}
