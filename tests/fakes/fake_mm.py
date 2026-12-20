"""A pretend ModemManager on a private bus: messages, sending and a USSD menu. Never touches the real modem.
SIGUSR1 delivers a new SMS. Sent messages are printed."""
import signal, sys
from gi.repository import Gio, GLib
MM="org.freedesktop.ModemManager1"; MP="/org/freedesktop/ModemManager1/Modem/0"
XML="""<node><interface name="org.freedesktop.DBus.ObjectManager"><method name="GetManagedObjects"><arg type="a{oa{sa{sv}}}" direction="out"/></method></interface>
<interface name="org.freedesktop.ModemManager1.Modem.Messaging"><method name="Create"><arg type="a{sv}" direction="in"/><arg type="o" direction="out"/></method><method name="Delete"><arg type="o" direction="in"/></method><signal name="Added"><arg type="o"/><arg type="b"/></signal></interface>
<interface name="org.freedesktop.ModemManager1.Modem.Modem3gpp.Ussd"><method name="Initiate"><arg type="s" direction="in"/><arg type="s" direction="out"/></method><method name="Respond"><arg type="s" direction="in"/><arg type="s" direction="out"/></method><method name="Cancel"/><property name="State" type="u" access="read"/></interface>
<interface name="org.freedesktop.ModemManager1.Sms"><method name="Send"/><property name="State" type="u" access="read"/><property name="PduType" type="u" access="read"/><property name="Number" type="s" access="read"/><property name="Text" type="s" access="read"/><property name="Timestamp" type="s" access="read"/><property name="Data" type="ay" access="read"/></interface></node>"""
I={i.name:i for i in Gio.DBusNodeInfo.new_for_xml(XML).interfaces}
bus=Gio.bus_get_sync(Gio.BusType.SYSTEM); sms={}; n=[0]; ussd=[1]; step=["top"]
def ids(): return [p for p,m in sms.items() if not m["out"]]
def add(number,text,stamp,state=3,pdu=1,out=False):
    p=f"/org/freedesktop/ModemManager1/SMS/{n[0]}"; n[0]+=1
    m=dict(Number=number,Text=text,Timestamp=stamp,State=state,PduType=pdu,out=out)
    def get(b,s,pa,i,name): return {"Number":GLib.Variant("s",m["Number"]),"Text":GLib.Variant("s",m["Text"]),"Timestamp":GLib.Variant("s",m["Timestamp"]),"State":GLib.Variant("u",m["State"]),"PduType":GLib.Variant("u",m["PduType"]),"Data":GLib.Variant("ay",b"")}[name]
    def call(b,s,pa,i,name,a,inv):
        def go():
            if m["Number"].endswith("000"): inv.return_dbus_error(MM+".Error.Core.Failed","Network rejected the message")
            else: print("SENT",m["Number"],repr(m["Text"]),flush=True); inv.return_value(None)
            return False
        GLib.timeout_add(1500,go)
    m["reg"]=bus.register_object(p,I[MM+".Sms"],call,get,None); sms[p]=m; return p
def objs(b,s,p,i,name,a,inv):
    inv.return_value(GLib.Variant("(a{oa{sa{sv}}})",({MP:{MM+".Modem.Messaging":{"Messages":GLib.Variant("ao",ids())},MM+".Modem.Modem3gpp.Ussd":{}}},)))
def msg(b,s,p,i,name,a,inv):
    if name=="Create":
        d=a.unpack()[0]; inv.return_value(GLib.Variant("(o)",(add(d["number"],d["text"],"",0,2,True),)))
    else:
        m=sms.pop(a.unpack()[0],None); print("DELETED" if m else "NO SUCH SMS",flush=True)
        if m: bus.unregister_object(m["reg"])
        inv.return_value(None)
def us(b,s,p,i,name,a,inv):
    t=a.unpack()[0] if a.n_children() else ""
    import os
    f=os.path.expanduser("~/.mode")
    if name=="Initiate" and t=="*2#" and not (os.path.exists(f) and open(f).read().startswith("allowed: 3g;")): return inv.return_dbus_error("org.freedesktop.ModemManager1.Error.MobileEquipment.NotSupported","Operation not supported")
    if name=="Cancel": ussd[0]=1; return inv.return_value(None)
    def go():
        if name=="Initiate" and t=="*999#": return inv.return_dbus_error(MM+".Error.Core.Failed","Network does not support this code")
        if name=="Initiate": ussd[0]=3; step[0]="top"; r="Welcome\n1. Balance\n2. Data bundles\n0. Exit"
        elif step[0]=="top" and t=="2": step[0]="data"; r="Data bundles: select 1 for daily 1 GB, 2 for weekly 5 GB, 3 for a gift"
        elif step[0]=="data" and t=="3": step[0]="gift"; r="Enter the phone number of your friend"
        elif step[0]=="data" and t=="9": return inv.return_dbus_error(MM+".Error.Core.Failed","Session timed out")
        else: ussd[0]=1; r="Your balance is 12.50" if t=="1" and step[0]=="top" else "Thank you"
        inv.return_value(GLib.Variant("(s)",(r,)))
    GLib.timeout_add(1500,lambda:(go(),False)[1])
bus.register_object("/org/freedesktop/ModemManager1",I["org.freedesktop.DBus.ObjectManager"],objs,None,None)
bus.register_object(MP,I[MM+".Modem.Messaging"],msg,None,None)
bus.register_object(MP,I[MM+".Modem.Modem3gpp.Ussd"],us,lambda *a:GLib.Variant("u",ussd[0]),None)
add("CARRIER","Welcome to the test network. Dial *100# for your balance.","2026-12-10T09:00:00+02")
add("+15550100111","مرحبا، هل وصلت الرسالة؟","2026-12-14T18:20:00+02"); add("0912000111","Are we still on for tomorrow?","2026-12-15T10:05:00+02")
add("+15550100222","half arrived","2026-12-15T11:00:00+02",state=2)
def deliver(*_):
    p=add("+15550100111",f"New message {n[0]}","2026-12-15T20:0%d:00+02"%(n[0]%10)); bus.emit_signal(None,MP,MM+".Modem.Messaging","Added",GLib.Variant("(ob)",(p,True))); return True
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT,signal.SIGUSR1,deliver)
Gio.bus_own_name_on_connection(bus,MM,Gio.BusNameOwnerFlags.NONE,None,None); print("ready",flush=True); GLib.MainLoop().run()
