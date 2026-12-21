using System;
using System.Runtime.InteropServices;

public sealed class ExplorerFolderPicker : IDisposable
{
    private IFileDialog dialog;

    public ExplorerFolderPicker(string initialFolder)
    {
        dialog = (IFileDialog)Activator.CreateInstance(Type.GetTypeFromCLSID(
            new Guid("DC1C5A9C-E88A-4DDE-A5A1-60F82A20AEF7")));
        try
        {
            uint options;
            dialog.GetOptions(out options);
            // Pick an existing filesystem folder while preserving Explorer navigation.
            dialog.SetOptions(options | 0x20 | 0x40 | 0x800 | 0x8);
            dialog.SetTitle("Choose a Custom Game folder");
            dialog.SetOkButtonLabel("Select Custom Game");
            IShellItem folder;
            Guid iid = typeof(IShellItem).GUID;
            SHCreateItemFromParsingName(initialFolder, IntPtr.Zero, ref iid, out folder);
            try { dialog.SetFolder(folder); }
            finally { Marshal.FinalReleaseComObject(folder); }
        }
        catch
        {
            Dispose();
            throw;
        }
    }

    public string ShowDialog()
    {
        int result = dialog.Show(IntPtr.Zero);
        if (result == unchecked((int)0x800704C7)) return null;
        Marshal.ThrowExceptionForHR(result);
        IShellItem selection;
        dialog.GetResult(out selection);
        try
        {
            IntPtr path;
            selection.GetDisplayName(0x80058000, out path);
            try { return Marshal.PtrToStringUni(path); }
            finally { Marshal.FreeCoTaskMem(path); }
        }
        finally { Marshal.FinalReleaseComObject(selection); }
    }

    public void Dispose()
    {
        if (dialog != null)
        {
            Marshal.FinalReleaseComObject(dialog);
            dialog = null;
        }
    }

    [DllImport("shell32.dll", CharSet = CharSet.Unicode, PreserveSig = false)]
    private static extern void SHCreateItemFromParsingName(
        string path, IntPtr context, ref Guid iid,
        [MarshalAs(UnmanagedType.Interface)] out IShellItem item);

    [ComImport, Guid("42F85136-DB7E-439C-85F1-E4075D135FC8"),
     InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IFileDialog
    {
        [PreserveSig] int Show(IntPtr owner);
        void SetFileTypes(uint count, IntPtr filters);
        void SetFileTypeIndex(uint index);
        void GetFileTypeIndex(out uint index);
        void Advise(IntPtr events, out uint cookie);
        void Unadvise(uint cookie);
        void SetOptions(uint options);
        void GetOptions(out uint options);
        void SetDefaultFolder(IShellItem folder);
        void SetFolder(IShellItem folder);
        void GetFolder(out IShellItem folder);
        void GetCurrentSelection(out IShellItem selection);
        void SetFileName([MarshalAs(UnmanagedType.LPWStr)] string name);
        void GetFileName(out IntPtr name);
        void SetTitle([MarshalAs(UnmanagedType.LPWStr)] string title);
        void SetOkButtonLabel([MarshalAs(UnmanagedType.LPWStr)] string label);
        void SetFileNameLabel([MarshalAs(UnmanagedType.LPWStr)] string label);
        void GetResult(out IShellItem result);
        void AddPlace(IShellItem folder, uint location);
        void SetDefaultExtension([MarshalAs(UnmanagedType.LPWStr)] string extension);
        void Close(int result);
        void SetClientGuid(ref Guid guid);
        void ClearClientData();
        void SetFilter(IntPtr filter);
    }

    [ComImport, Guid("43826D1E-E718-42EE-BC55-A1E261C37BFE"),
     InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IShellItem
    {
        void BindToHandler(IntPtr context, ref Guid handler, ref Guid iid, out IntPtr result);
        void GetParent(out IShellItem parent);
        void GetDisplayName(uint type, out IntPtr name);
        void GetAttributes(uint mask, out uint attributes);
        void Compare(IShellItem other, uint hint, out int order);
    }
}
