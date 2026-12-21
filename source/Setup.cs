using System;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Diagnostics;
using System.Drawing;
using System.Threading.Tasks;
using System.Windows.Forms;
using System.Security.Cryptography;

[assembly: AssemblyTitle("MMT Menu Setup")]
[assembly: AssemblyProduct("MMT Menu")]
[assembly: AssemblyVersion("1.1.0.917")]

sealed class Setup : Form {
    readonly string target = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), "SM Tile maker mod");
    readonly Button next = new Button(), cancel = new Button();
    readonly CheckBox desktop = new CheckBox();
    readonly Label message = new Label();
    readonly ProgressBar progress = new ProgressBar();
    bool busy, installed;
    static readonly Color purple = Color.FromArgb(59,29,59);

    Setup() {
        Text = "MMT Menu Setup";
        Font = new Font("Segoe UI", 10);
        AutoScaleMode = AutoScaleMode.Dpi;
        ClientSize = new Size(540,364);
        FormBorderStyle = FormBorderStyle.FixedDialog;
        StartPosition = FormStartPosition.CenterScreen;
        MaximizeBox = false;
        BackColor = Color.White;
        Label title = new Label {Text="MMT Menu", Font=new Font("Segoe UI",21,FontStyle.Bold), ForeColor=Color.White, BackColor=purple, Padding=new Padding(23,13,0,0)};
        title.SetBounds(0,0,540,65);
        Label sub = new Label {Text="Scrap Mechanic   /   1.1.0.917     -     Windows x64", ForeColor=Color.White,BackColor=purple,Padding=new Padding(27,0,0,0)};
        sub.SetBounds(0,65,540,32);
        message.SetBounds(28,114,484,103);
        message.Text="Close Mod Tool, Tile Maker, World Builder and MMT Menu first. Setup checks compatibility, installs the menu and applies your saved settings. The public beta omits the playtest save. See README for details.\r\n\r\n"+target;
        desktop.Text="Create a desktop shortcut";
        desktop.SetBounds(28,222,475,28);
        desktop.Checked=true;
        progress.SetBounds(28,262,484,6);
        next.SetBounds(371,298,141,42);
        next.Text="Install";
        next.BackColor=purple; next.ForeColor=Color.White; next.FlatStyle=FlatStyle.Flat;
        cancel.SetBounds(239,298,120,42);
        cancel.Text="Cancel"; cancel.FlatStyle=FlatStyle.Flat;
        cancel.Click+=delegate {Close();};
        next.Click+=Run;
        FormClosing+=delegate(object sender, FormClosingEventArgs e){if(busy)e.Cancel=true;};
        Controls.AddRange(new Control[]{title,sub,message,desktop,progress,next,cancel});
        CancelButton=cancel;
    }

    static void Extract(string stage) {
        using(Stream payload=Assembly.GetExecutingAssembly().GetManifestResourceStream("MMT.zip")) {
            using(var sha=SHA256.Create()) {
                string hash=BitConverter.ToString(sha.ComputeHash(payload)).Replace("-","");
                if(!hash.Equals(Payload.Hash,StringComparison.OrdinalIgnoreCase)) throw new InvalidDataException("Setup data is damaged.");
            }
            payload.Position=0;
            using(var zip=new ZipArchive(payload,ZipArchiveMode.Read)) {
                foreach(var e in zip.Entries) {
                    var path=Path.GetFullPath(Path.Combine(stage,e.FullName));
                    if(!path.StartsWith(stage+Path.DirectorySeparatorChar,StringComparison.OrdinalIgnoreCase) || e.FullName.Contains(":")) throw new InvalidDataException("Invalid package path.");
                    Directory.CreateDirectory(Path.GetDirectoryName(path));
                    using(var input=e.Open())
                    using(var output=new FileStream(path,FileMode.CreateNew,FileAccess.Write)) input.CopyTo(output);
                }
            }
        }
        foreach(string file in new[]{"InstallMMT.ps1","MMT Menu.exe","app/ModMenu.ps1","app/VT-section.bin","app/World-section.bin","LICENSE"})
            if(!File.Exists(Path.Combine(stage,file))) throw new InvalidDataException("Missing "+file);
    }

    static void Prepare(bool check) {
        var parent=check ? Path.GetTempPath() : Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles);
        var name="MMT-Setup-"+Guid.NewGuid().ToString("N");
        var stage=Path.GetFullPath(Path.Combine(parent,name));
        Directory.CreateDirectory(stage);
        try {
            Extract(stage);
            if(check)return;
            var shell=Path.Combine(Environment.SystemDirectory,@"WindowsPowerShell\v1.0\powershell.exe");
            var info=new ProcessStartInfo(shell,"-NoProfile -NonInteractive -ExecutionPolicy Bypass -File \""+Path.Combine(stage,"InstallMMT.ps1")+"\" -SetupMode");
            info.WorkingDirectory=stage; info.UseShellExecute=false; info.CreateNoWindow=true;
            info.RedirectStandardError=true;
            using(var child=Process.Start(info)) {
                string errors=child.StandardError.ReadToEnd();
                child.WaitForExit();
                if(child.ExitCode!=0) throw new Exception(String.IsNullOrWhiteSpace(errors)?"Installation failed. Check Steam and close the editors.":errors.Trim());
            }
        } finally {
            if(Path.GetDirectoryName(stage).Equals(Path.GetFullPath(parent).TrimEnd('\\'),StringComparison.OrdinalIgnoreCase)
                && Path.GetFileName(stage)==name && (File.GetAttributes(stage)&FileAttributes.ReparsePoint)==0)
                Directory.Delete(stage,true);
        }
    }

    async void Run(object sender,EventArgs e) {
        if(busy)return;
        if(installed) {
            try { Process.Start(Path.Combine(target,"MMT Menu.exe")); Close(); }
            catch(Exception ex){ MessageBox.Show(this,ex.Message,Text); }
            return;
        }
        busy=true; next.Enabled=cancel.Enabled=desktop.Enabled=false;
        progress.Style=ProgressBarStyle.Marquee;
        message.Text="Checking the package and installing MMT Menu...";
        try {
            await Task.Run(()=>Prepare(false));
            installed=true;
            message.Text="MMT Menu is installed. Open Parameters to choose features. Use OFF and Apply settings before changing game versions.\r\n\r\n"+target;
            if(desktop.Checked)try {
                dynamic shell=Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
                dynamic link=shell.CreateShortcut(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory),"MMT Menu.lnk"));
                link.TargetPath=Path.Combine(target,"MMT Menu.exe"); link.WorkingDirectory=target; link.Save();
            } catch(Exception ex){ MessageBox.Show(this,"Installed, but the shortcut could not be created.\r\n"+ex.Message,Text); }
            desktop.Visible=false; next.Text="Open MMT"; cancel.Text="Finish";
        } catch(Exception ex) {
            message.Text="Setup could not finish. Resolve the issue below and try again.";
            MessageBox.Show(this,ex.Message,Text,MessageBoxButtons.OK,MessageBoxIcon.Warning);
            next.Text="Retry"; desktop.Enabled=true;
        } finally {
            busy=false; next.Enabled=cancel.Enabled=true;
            progress.Style=ProgressBarStyle.Blocks; progress.Value=installed?100:0;
        }
    }
    [STAThread] static int Main(string[] args) {
        if(args.Length==1 && args[0]=="--check") {
            try {Prepare(true);return 0;} catch{return 1;}
        }
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Application.Run(new Setup());
        return 0;
    }
}
