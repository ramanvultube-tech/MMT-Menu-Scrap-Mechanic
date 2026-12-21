using System;
using System.IO;
using System.Text;
using System.Runtime.InteropServices;
using System.Security.Cryptography;

public static class MMTLocalResources {
    [DllImport("winsqlite3.dll", CharSet=CharSet.Unicode, ExactSpelling=true)]
    static extern int sqlite3_open16(string file, out IntPtr db);
    [DllImport("winsqlite3.dll", ExactSpelling=true)]
    static extern int sqlite3_exec(IntPtr db, byte[] sql, IntPtr callback, IntPtr context, IntPtr error);
    [DllImport("winsqlite3.dll", ExactSpelling=true)]
    static extern int sqlite3_close(IntPtr db);
    [DllImport("winsqlite3.dll", ExactSpelling=true)]
    static extern IntPtr sqlite3_errmsg16(IntPtr db);
    static string Hex(byte[] data) {return BitConverter.ToString(data).Replace("-","").ToLowerInvariant();}
    static string Hash(byte[] data,int offset) {
        using(var sha=SHA256.Create()) return Hex(sha.ComputeHash(data,offset,data.Length-offset));
    }
    public static void Save(string gameExe,string localId,string file) {
        // Accept only the reviewed 917 schema. Never execute arbitrary SQL from a disk image.
        var data=File.ReadAllBytes(gameExe);
        int start=Encoding.ASCII.GetString(data).IndexOf("CREATE TABLE Game(\n",StringComparison.Ordinal);
        const int length=3200;
        if(start<0 || start+length>=data.Length || data[start+length]!=0)
            throw new InvalidDataException("Scrap Mechanic save schema not found. Check the game version.");
        var schema=new byte[length];
        Buffer.BlockCopy(data,start,schema,0,length);
        if(Hash(schema,0)!="13607cbcda18e9ee749100aa59111aa2c03f09b6fe99e73886d37f9b7288a5d2")
            throw new InvalidDataException("Unknown Scrap Mechanic save schema. Expected 1.1.0.917.");
        // One local mod with no Workshop ID. The save format stores UUID bytes in reverse network order.
        var uuid=Guid.Parse(localId).ToString("N");
        var mods=new StringBuilder("000000010000000000000000");
        for(int i=30;i>=0;i-=2)mods.Append(uuid.Substring(i,2));
        var counters=new StringBuilder("00000011");
        for(int i=0;i<17;i++)counters.Append("00000001");
        // Preserve the known working format-30 bootstrap header. No character or world data.
        var sql="PRAGMA page_size=4096;BEGIN;"+Encoding.ASCII.GetString(schema)+
            "INSERT INTO Game(savegameversion,flags,seed,gametick,mods,uniqueIds,gameversion,buildnumber) VALUES(30,15,0,0,X'"+
            mods+"',X'"+counters+"','1.0.7a',903);COMMIT;\0";
        if(File.Exists(file))throw new IOException("Setup needs a new temporary database.");
        IntPtr db;
        int rc=sqlite3_open16(file,out db);
        try {
            if(rc!=0 || sqlite3_exec(db,Encoding.UTF8.GetBytes(sql),IntPtr.Zero,IntPtr.Zero,IntPtr.Zero)!=0)
                throw new IOException("Unable to create the playtest save. "+(db==IntPtr.Zero?"":Marshal.PtrToStringUni(sqlite3_errmsg16(db))));
        } finally {if(db!=IntPtr.Zero)sqlite3_close(db);}
    }

    // LZ4 match lengths beyond the four-byte match and 15 inline length units.
    static void Match(BinaryWriter w,int length) {
        int n=length-19;
        while(n>=255){w.Write((byte)255);n-=255;}
        w.Write(checked((byte)n));
    }
    public static void Blank(string file) {
        using(var m=new MemoryStream())
        using(var w=new BinaryWriter(m)){
            // One flat cell, six terrain detail levels and one empty clutter grid.
            w.Write(Encoding.ASCII.GetBytes("TILE"));w.Write(15);w.Write(Guid.NewGuid().ToByteArray());
            w.Write(0);w.Write(0);w.Write(1);w.Write(1);w.Write(60);w.Write(388);
            w.Write(448);w.Write(0);w.Write(0x800000);
            m.Position=448;
            for(int i=0;i<6;i++){
                int edge=(32>>i)+1, ground=edge*edge*8;
                // Uncompressed byte counts for the six format-15 terrain layers.
                int total=new int[]{42512,11024,2960,848,272,104}[i];
                int start=(int)m.Position;
                w.Write((byte)0x8f);w.Write(0);w.Write(-1);w.Write((ushort)8);Match(w,ground-7);
                w.Write((byte)15);w.Write((ushort)1);Match(w,total-ground-6);
                w.Write((byte)0x50);w.Write(0);w.Write((byte)0);
                int end=(int)m.Position;
                m.Position=60+4*i;w.Write(start);m.Position+=20;w.Write(end-start);m.Position+=20;w.Write(total);
                m.Position=end;
            }
            int grid=(int)m.Position;
            w.Write((byte)0x2f);w.Write((ushort)0xff00);w.Write((ushort)1);Match(w,16385-7);
            w.Write((byte)0x50);w.Write(-1);w.Write((byte)255);
            int size=(int)m.Position;
            m.Position=132;w.Write(grid);w.Write(size-grid);w.Write(16385);
            m.Position=52;w.Write(size-448);
            byte[] result=m.ToArray();
            if(Hash(result,24)!="f807555dcf3b845bb5986f72554bd5f2a5d4dc76e45c9ea93507223b1066bc95")
                throw new InvalidDataException("Generated conversion tile failed verification.");
            File.WriteAllBytes(file,result);
        }
    }
}
