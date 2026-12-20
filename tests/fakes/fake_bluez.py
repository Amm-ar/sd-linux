"""A pretend BlueZ on the private system bus of virtual-display.sh. Never touches the real adapter. Prints what is asked of it.
SIGUSR1: a phone asks to pair by itself."""
import signal
from gi.repository import Gio, GLib
A="org.bluez.Adapter1"; D="org.bluez.Device1"; B="org.bluez.Battery1"; H="/org/bluez/hci0"; P="org.freedesktop.DBus.Properties"; V=GLib.Variant
XML="""<node><interface name="org.freedesktop.DBus.ObjectManager"><method name="GetManagedObjects"><arg type="a{oa{sa{sv}}}" direction="out"/></method><signal name="InterfacesAdded"><arg type="o"/><arg type="a{sa{sv}}"/></signal><signal name="InterfacesRemoved"><arg type="o"/><arg type="as"/></signal></interface>
<interface name="org.bluez.AgentManager1"><method name="RegisterAgent"><arg type="o" direction="in"/><arg type="s" direction="in"/></method><method name="RequestDefaultAgent"><arg type="o" direction="in"/></method><method name="UnregisterAgent"><arg type="o" direction="in"/></method></interface>
<interface name="org.bluez.Adapter1"><method name="StartDiscovery"/><method name="StopDiscovery"/><method name="RemoveDevice"><arg type="o" direction="in"/></method></interface>
<interface name="org.bluez.Device1"><method name="Connect"/><method name="Disconnect"/><method name="Pair"/><method name="CancelPairing"/></interface>
<interface name="org.freedesktop.DBus.Properties"><method name="Get"><arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="v" direction="out"/></method><method name="GetAll"><arg type="s" direction="in"/><arg type="a{sv}" direction="out"/></method><method name="Set"><arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="v" direction="in"/></method><signal name="PropertiesChanged"><arg type="s"/><arg type="a{sv}"/><arg type="as"/></signal></interface></node>"""
I={i.name:i for i in Gio.DBusNodeInfo.new_for_xml(XML).interfaces}
bus=Gio.bus_get_sync(Gio.BusType.SYSTEM); agent=[None]; regs={}; pending={}
objs={H:{A:{"Address":V("s","00:00:00:00:00:01"),"Name":V("s","test"),"Alias":V("s","test"),"Powered":V("b",True),"PowerState":V("s","on"),"Discoverable":V("b",False),"DiscoverableTimeout":V("u",180),"Discovering":V("b",False),"Pairable":V("b",True),"PairableTimeout":V("u",0)}}}
def dev(n,name,icon,paired=False,connected=False,battery=None):
    mac=f"AA:00:00:00:00:{n:02X}"; p=H+"/dev_"+mac.replace(":","_")
    d={"Address":V("s",mac),"Alias":V("s",name or mac.replace(":","-")),"Paired":V("b",paired),"Bonded":V("b",paired),"Trusted":V("b",paired),"Blocked":V("b",False),"Connected":V("b",connected),"Adapter":V("o",H),"Icon":V("s",icon)}
    if name: d["Name"]=V("s",name)
    o={D:d}
    if battery: o[B]={"Percentage":V("y",battery)}
    return p,o
near=dict([dev(3,"Phone","phone"),dev(4,"Old speaker","audio-card"),dev(5,"Desk keyboard","input-keyboard"),dev(6,"Earbuds","audio-headset"),dev(7,"","" ),dev(8,"Silent box","computer")])
HOW={"Phone":"RequestConfirmation","Old speaker":"RequestPinCode","Desk keyboard":"DisplayPasskey","Earbuds":None}
def emit(p,i,s,a): bus.emit_signal(None,p,i,s,a)
def put(p,i,**k): objs[p][i].update(k); emit(p,P,"PropertiesChanged",V("(sa{sv}as)",(i,k,[])))
def add(p,o):
    if p in objs: return
    objs[p]=o; reg(p); emit("/","org.freedesktop.DBus.ObjectManager","InterfacesAdded",V("(oa{sa{sv}})",(p,o)))
def rm(p):
    o=objs.pop(p); [bus.unregister_object(r) for r in regs.pop(p)]; emit("/","org.freedesktop.DBus.ObjectManager","InterfacesRemoved",V("(oas)",(p,list(o))))
def reg(p): regs[p]=[bus.register_object(p,I[i],call,None,None) for i in ([D] if "dev_" in p else [A])+[P]]
def err(inv,n): inv.return_dbus_error("org.bluez.Error."+n,n)
def ask(p,how,then):
    if not how: return then(True,None)
    a={"RequestConfirmation":V("(ou)",(p,42917)),"RequestPinCode":V("(o)",(p,)),"DisplayPasskey":V("(ouq)",(p,731604,0)),"RequestAuthorization":V("(o)",(p,))}[how]
    def fin(b,r):
        try: v=b.call_finish(r).unpack()
        except GLib.Error as e: print("AGENT SAID NO",how,flush=True); return then(False,None)
        print("AGENT",how,v,flush=True)
        if how=="DisplayPasskey": return GLib.timeout_add(6000,lambda: then(True,None) and False)
        then(how!="RequestPinCode" or v==("0000",),v)
    bus.call(agent[0][0],agent[0][1],"org.bluez.Agent1",how,a,None,0,60000,None,fin)
def call(b,s,p,i,name,a,inv):
    a=a.unpack() if a else ()
    if i==P:
        if name=="GetAll": return inv.return_value(V("(a{sv})",(objs[p].get(a[0],{}),)))
        if name=="Get": return inv.return_value(V("(v)",(objs[p][a[0]][a[1]],)))
        print("SET",p[-17:],a[1],a[2],flush=True); t=objs[p][a[0]].get(a[1],V("b",True)).get_type_string(); put(p,a[0],**{a[1]:V(t,a[2])}); return inv.return_value(None)
    print(name,p[-17:],a,flush=True)
    if name=="RegisterAgent": agent[0]=(s,a[0]); return inv.return_value(None)
    if name in("RequestDefaultAgent","UnregisterAgent"): return inv.return_value(None)
    if name=="StartDiscovery":
        put(p,A,Discovering=V("b",True)); [GLib.timeout_add(400*n,lambda x=x: add(*x) and False) for n,x in enumerate(near.items(),1)]; return inv.return_value(None)
    if name=="StopDiscovery": put(p,A,Discovering=V("b",False)); return inv.return_value(None)
    if name=="RemoveDevice": rm(a[0]); return inv.return_value(None)
    if name=="Disconnect": put(p,D,Connected=V("b",False)); return inv.return_value(None)
    who=objs[p][D]["Alias"].unpack()
    if name=="Connect":
        def go():
            if who=="Phone": return err(inv,"NotAvailable")
            put(p,D,Connected=V("b",True)); inv.return_value(None)
        GLib.timeout_add(1200,lambda: go() and False); return
    if name=="CancelPairing":
        x=pending.pop(p,None); x and err(x,"AuthenticationCanceled"); bus.call(agent[0][0],agent[0][1],"org.bluez.Agent1","Cancel",None,None,0,-1,None,None); return inv.return_value(None)
    pending[p]=inv
    if who=="Silent box": GLib.timeout_add(4000,lambda: (pending.pop(p,None) and inv.return_dbus_error("org.bluez.Error.ConnectionAttemptFailed","Page Timeout")) and False); return
    def then(ok,v):
        if not pending.pop(p,None): return
        if ok: put(p,D,Paired=V("b",True),Bonded=V("b",True)); inv.return_value(None)
        else: err(inv,"AuthenticationFailed")
    GLib.timeout_add(800,lambda: ask(p,HOW[who],then) and False)
def managed(b,s,p,i,n,a,inv): inv.return_value(V("(a{oa{sa{sv}}})",(objs,)))
def incoming():
    p,o=dev(9,"Visitor phone","phone"); add(p,o); GLib.timeout_add(500,lambda: ask(p,"RequestConfirmation",lambda ok,v: ok and put(p,D,Paired=V("b",True))) and False); return True
for x in (dev(1,"Headphones","audio-headset",True,True,72),dev(2,"Travel mouse","input-mouse",True)): objs[x[0]]=x[1]
for p in list(objs): reg(p)
bus.register_object("/",I["org.freedesktop.DBus.ObjectManager"],managed,None,None); bus.register_object("/org/bluez",I["org.bluez.AgentManager1"],call,None,None)
Gio.bus_own_name_on_connection(bus,"org.bluez",0,None,None); GLib.unix_signal_add(0,signal.SIGUSR1,incoming); GLib.MainLoop().run()
