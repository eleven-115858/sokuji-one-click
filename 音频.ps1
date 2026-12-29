# 列出、读取、切换 Windows 的默认录音/播放设备（不装别的软件，用系统自带接口）
if (-not ('AudioSw.Audio' -as [type])) {
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices; using System.Collections.Generic;
namespace AudioSw {
 [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDeviceEnumeratorCom {}
 [Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
 interface IMMDeviceEnumerator { [PreserveSig] int EnumAudioEndpoints(int dataFlow, int stateMask, out IMMDeviceCollection devices); [PreserveSig] int GetDefaultAudioEndpoint(int dataFlow, int role, out IMMDevice endpoint); }
 [Guid("0BD7A1BE-7A1A-44DB-8397-CC5392387B5E"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
 interface IMMDeviceCollection { [PreserveSig] int GetCount(out int count); [PreserveSig] int Item(int index, out IMMDevice device); }
 [Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
 interface IMMDevice { [PreserveSig] int Activate(ref Guid iid, int clsCtx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o); [PreserveSig] int OpenPropertyStore(int access, out IPropertyStore props); [PreserveSig] int GetId([MarshalAs(UnmanagedType.LPWStr)] out string id); [PreserveSig] int GetState(out int state); }
 [Guid("886d8eeb-8cf2-4446-8d02-cdba1dbdcf99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
 interface IPropertyStore { [PreserveSig] int GetCount(out int c); [PreserveSig] int GetAt(int i, out PROPERTYKEY key); [PreserveSig] int GetValue(ref PROPERTYKEY key, out PROPVARIANT v); }
 [StructLayout(LayoutKind.Sequential)] struct PROPERTYKEY { public Guid fmtid; public int pid; }
 [StructLayout(LayoutKind.Explicit, Size=24)] struct PROPVARIANT { [FieldOffset(0)] public short vt; [FieldOffset(8)] public IntPtr p; }
 [Guid("F8679F50-850A-41CF-9C72-430F290290C8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
 interface IPolicyConfig { [PreserveSig] int a1(); [PreserveSig] int a2(); [PreserveSig] int a3(); [PreserveSig] int a4(); [PreserveSig] int a5(); [PreserveSig] int a6(); [PreserveSig] int a7(); [PreserveSig] int a8(); [PreserveSig] int a9(); [PreserveSig] int a10(); [PreserveSig] int SetDefaultEndpoint([MarshalAs(UnmanagedType.LPWStr)] string id, int role); [PreserveSig] int a12(); }
 [ComImport, Guid("870AF99C-171D-4F9E-AF0D-E63DF40C2BC9")] class PolicyConfigClient {}
 public static class Audio {
  static string Name(IMMDevice d) { IPropertyStore s; if (d.OpenPropertyStore(0, out s) != 0) return ""; var k = new PROPERTYKEY { fmtid = new Guid("a45c254e-df1c-4efd-8020-67d146a850e0"), pid = 14 }; PROPVARIANT v; if (s.GetValue(ref k, out v) != 0 || v.p == IntPtr.Zero) return ""; return Marshal.PtrToStringUni(v.p); }
  // flow: 0 播放, 1 录音。只列正在用的设备。返回 [名字, 编号]
  public static List<string[]> List(int flow) { var r = new List<string[]>(); var e = (IMMDeviceEnumerator)new MMDeviceEnumeratorCom(); IMMDeviceCollection c; if (e.EnumAudioEndpoints(flow, 1, out c) != 0) return r; int n; c.GetCount(out n); for (int i = 0; i < n; i++) { IMMDevice d; c.Item(i, out d); string id; d.GetId(out id); r.Add(new[] { Name(d), id }); } return r; }
  // role: 0 普通, 2 通话。返回 [名字, 编号]，没有默认设备时返回 null
  public static string[] GetDefault(int flow, int role) { var e = (IMMDeviceEnumerator)new MMDeviceEnumeratorCom(); IMMDevice d; if (e.GetDefaultAudioEndpoint(flow, role, out d) != 0 || d == null) return null; string id; d.GetId(out id); return new[] { Name(d), id }; }
  public static int SetDefault(string id, int role) { var p = (IPolicyConfig)new PolicyConfigClient(); return p.SetDefaultEndpoint(id, role); }
 }
}
'@
}
