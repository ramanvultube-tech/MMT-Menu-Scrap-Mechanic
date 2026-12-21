using System;
using System.IO;
using System.Text;
using System.Collections.Generic;

// Preserve FBX properties byte-for-byte, including compressed geometry arrays.
// Only add a white color layer on mesh geometries without authored colors.
public sealed class NativeMeshColors {
    public sealed class Result { public byte[] Bytes; public int AddedGeometryCount; }
    sealed class Node {
        public string Name; public byte[] Props; public ulong Count;
        public bool Terminator; public readonly List<Node> Children=new List<Node>();
    }
    readonly byte[] input; readonly bool large; readonly int header;
    NativeMeshColors(byte[] data) {
        input=data;
        if (data.Length<27 || Encoding.ASCII.GetString(data,0,20)!="Kaydara FBX Binary  " || data[20]!=0 || data[21]!=26 || data[22]!=0)
            throw new InvalidDataException("Expected a binary FBX mesh.");
        uint version=BitConverter.ToUInt32(data,23);
        if (version<7000 || version>7700) throw new InvalidDataException("Unsupported FBX version.");
        large=version>=7500;header=large?25:13;
    }
    ulong UInt(ref int pos) {
        ulong value=large?BitConverter.ToUInt64(input,pos):BitConverter.ToUInt32(input,pos);
        pos+=large?8:4;return value;
    }
    Node Read(ref int pos) {
        if (pos<27 || pos>input.Length-header) throw new InvalidDataException("Truncated FBX node.");
        ulong end=UInt(ref pos), count=UInt(ref pos), length=UInt(ref pos);
        byte nameLength=input[pos++];
        if (end==0) {
            if (count!=0 || length!=0 || nameLength!=0) throw new InvalidDataException("Invalid FBX terminator.");
            return null;
        }
        if (end>(ulong)input.Length || length>int.MaxValue || (ulong)pos+nameLength+length>end)
            throw new InvalidDataException("Invalid FBX node bounds.");
        var node=new Node {Name=Encoding.UTF8.GetString(input,pos,nameLength),Count=count};
        pos+=nameLength;node.Props=new byte[(int)length];Array.Copy(input,pos,node.Props,0,(int)length);pos+=(int)length;
        while ((ulong)pos<end) {
            Node child=Read(ref pos);
            if(child==null) {node.Terminator=true;break;}
            node.Children.Add(child);
        }
        if ((ulong)pos!=end) throw new InvalidDataException("FBX child bounds mismatch.");
        return node;
    }
    static Node Find(Node parent,string name) {return parent.Children.Find(n=>n.Name==name);}
    static Node IntNode(string name,int value) {
        byte[] p=new byte[5];p[0]=(byte)'I';Array.Copy(BitConverter.GetBytes(value),0,p,1,4);
        return new Node{Name=name,Count=1,Props=p};
    }
    static Node TextNode(string name,string value) {
        byte[] text=Encoding.UTF8.GetBytes(value),p=new byte[5+text.Length];p[0]=(byte)'S';
        Array.Copy(BitConverter.GetBytes(text.Length),0,p,1,4);Array.Copy(text,0,p,5,text.Length);
        return new Node{Name=name,Count=1,Props=p};
    }
    static Node Parent(string name) {return new Node{Name=name,Count=0,Props=new byte[0],Terminator=true};}
    static int AddColors(Node node) {
        int added=0;
        if(node.Name=="Geometry" && Find(node,"Vertices")!=null && Find(node,"PolygonVertexIndex")!=null && Find(node,"LayerElementColor")==null) {
            Node indices=Find(node,"PolygonVertexIndex");
            if(indices.Props.Length<13 || indices.Props[0]!=(byte)'i') throw new InvalidDataException("Invalid FBX polygon array.");
            int corners=BitConverter.ToInt32(indices.Props,1);
            if(corners<=0 || corners>int.MaxValue/32) throw new InvalidDataException("Invalid FBX polygon count.");
            int count=checked(corners*4);
            byte[] props=new byte[checked(13+count*8)];props[0]=(byte)'d';
            Array.Copy(BitConverter.GetBytes(count),0,props,1,4);
            Array.Copy(BitConverter.GetBytes(count*8),0,props,9,4);
            byte[] white=BitConverter.GetBytes(1.0);
            for(int i=0;i<count;i++) Array.Copy(white,0,props,13+i*8,8);
            Node color=IntNode("LayerElementColor",0);color.Terminator=true;
            color.Children.Add(IntNode("Version",101));color.Children.Add(TextNode("Name",""));
            color.Children.Add(TextNode("MappingInformationType","ByPolygonVertex"));
            color.Children.Add(TextNode("ReferenceInformationType","Direct"));
            color.Children.Add(new Node{Name="Colors",Count=1,Props=props});
            node.Children.Add(color);
            Node layer=node.Children.Find(n=>n.Name=="Layer" && n.Props.Length>=5 && n.Props[0]=='I' && BitConverter.ToInt32(n.Props,1)==0);
            if(layer==null) {layer=IntNode("Layer",0);layer.Terminator=true;layer.Children.Add(IntNode("Version",100));node.Children.Add(layer);}
            Node element=Parent("LayerElement");element.Children.Add(TextNode("Type","LayerElementColor"));element.Children.Add(IntNode("TypedIndex",0));layer.Children.Add(element);
            added++;
        }
        foreach(Node child in node.Children) added+=AddColors(child);
        return added;
    }
    void Number(BinaryWriter writer,ulong value) {
        if(large) writer.Write(value);else writer.Write(checked((uint)value));
    }
    void Write(BinaryWriter writer,Node node) {
        long start=writer.BaseStream.Position;writer.Write(new byte[header]);
        byte[] name=Encoding.UTF8.GetBytes(node.Name);writer.Write(name);writer.Write(node.Props);
        foreach(Node child in node.Children) Write(writer,child);
        if(node.Terminator) writer.Write(new byte[header]);
        long end=writer.BaseStream.Position;writer.BaseStream.Position=start;
        Number(writer,(ulong)end);Number(writer,node.Count);Number(writer,(ulong)node.Props.Length);writer.Write(checked((byte)name.Length));
        writer.BaseStream.Position=end;
    }
    public static Result FillMissing(byte[] data) {
        var fbx=new NativeMeshColors(data);int pos=27,added=0;
        var nodes=new List<Node>();
        while(true) {Node n=fbx.Read(ref pos);if(n==null) break;nodes.Add(n);added+=AddColors(n);}
        if(added==0) return new Result{Bytes=data,AddedGeometryCount=0};
        using(var stream=new MemoryStream()) using(var writer=new BinaryWriter(stream)) {
            writer.Write(data,0,27);foreach(Node n in nodes) fbx.Write(writer,n);writer.Write(new byte[fbx.header]);
            // The remaining footer is opaque: preserve its bytes, including any
            // vendor extension, instead of re-exporting the scene with Assimp.
            writer.Write(data,pos,data.Length-pos);
            return new Result{Bytes=stream.ToArray(),AddedGeometryCount=added};
        }
    }
}
