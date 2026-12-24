#!/usr/bin/env python3
"""Aus dem Abbild von Packer die drei Vorlagen machen: qcow2 (Proxmox), VHDX (Hyper-V, gezippt) und OVA (VMware).

    python3 werkzeuge/abbild.py      dist/vm-bau/vorlage.qcow2 → dist/vm/eduksx-suite-<Version>-vm.*

Braucht qemu-img, sonst nur die Python-Standardbibliothek.
"""
from __future__ import annotations

import hashlib
import json
import subprocess
import tarfile
import zipfile
from pathlib import Path

WURZEL = Path(__file__).resolve().parent.parent
GRENZE = 2 * 1024**3  # grösste Datei an einem GitHub-Release
KERNE, SPEICHER = 2, 4096

OVF = """<?xml version="1.0" encoding="UTF-8"?>
<Envelope xmlns="http://schemas.dmtf.org/ovf/envelope/1" xmlns:ovf="http://schemas.dmtf.org/ovf/envelope/1"
  xmlns:rasd="http://schemas.dmtf.org/wbem/wscim/1/cim-schema/2/CIM_ResourceAllocationSettingData"
  xmlns:vssd="http://schemas.dmtf.org/wbem/wscim/1/cim-schema/2/CIM_VirtualSystemSettingData"
  xmlns:vmw="http://www.vmware.com/schema/ovf">
  <References>
    <File ovf:id="datei1" ovf:href="{platte}" ovf:size="{groesse}"/>
  </References>
  <DiskSection>
    <Info>Platten</Info>
    <Disk ovf:diskId="platte1" ovf:fileRef="datei1" ovf:capacity="{kapazitaet}" ovf:capacityAllocationUnits="byte"
      ovf:format="http://www.vmware.com/interfaces/specifications/vmdk.html#streamOptimized"/>
  </DiskSection>
  <NetworkSection>
    <Info>Netze</Info>
    <Network ovf:name="VM Network"><Description>Schulnetz</Description></Network>
  </NetworkSection>
  <VirtualSystem ovf:id="eduksx-suite">
    <Info>EduKSX-Suite {version}</Info>
    <Name>EduKSX-Suite</Name>
    <OperatingSystemSection ovf:id="94" vmw:osType="ubuntu64Guest"><Info>Ubuntu 64 Bit</Info></OperatingSystemSection>
    <ProductSection>
      <Info>Produkt</Info>
      <Product>EduKSX-Suite</Product>
      <Version>{version}</Version>
    </ProductSection>
    <VirtualHardwareSection>
      <Info>Hardware</Info>
      <System>
        <vssd:ElementName>Virtual Hardware Family</vssd:ElementName>
        <vssd:InstanceID>0</vssd:InstanceID>
        <vssd:VirtualSystemIdentifier>EduKSX-Suite</vssd:VirtualSystemIdentifier>
        <vssd:VirtualSystemType>vmx-14</vssd:VirtualSystemType>
      </System>
      <Item>
        <rasd:AllocationUnits>hertz * 10^6</rasd:AllocationUnits>
        <rasd:ElementName>{kerne} CPU</rasd:ElementName>
        <rasd:InstanceID>1</rasd:InstanceID>
        <rasd:ResourceType>3</rasd:ResourceType>
        <rasd:VirtualQuantity>{kerne}</rasd:VirtualQuantity>
      </Item>
      <Item>
        <rasd:AllocationUnits>byte * 2^20</rasd:AllocationUnits>
        <rasd:ElementName>{speicher} MB</rasd:ElementName>
        <rasd:InstanceID>2</rasd:InstanceID>
        <rasd:ResourceType>4</rasd:ResourceType>
        <rasd:VirtualQuantity>{speicher}</rasd:VirtualQuantity>
      </Item>
      <Item>
        <rasd:Address>0</rasd:Address>
        <rasd:ElementName>SCSI</rasd:ElementName>
        <rasd:InstanceID>3</rasd:InstanceID>
        <rasd:ResourceSubType>VirtualSCSI</rasd:ResourceSubType>
        <rasd:ResourceType>6</rasd:ResourceType>
      </Item>
      <Item>
        <rasd:AddressOnParent>0</rasd:AddressOnParent>
        <rasd:ElementName>Platte</rasd:ElementName>
        <rasd:HostResource>ovf:/disk/platte1</rasd:HostResource>
        <rasd:InstanceID>4</rasd:InstanceID>
        <rasd:Parent>3</rasd:Parent>
        <rasd:ResourceType>17</rasd:ResourceType>
      </Item>
      <Item>
        <rasd:AddressOnParent>7</rasd:AddressOnParent>
        <rasd:AutomaticAllocation>true</rasd:AutomaticAllocation>
        <rasd:Connection>VM Network</rasd:Connection>
        <rasd:ElementName>Netz</rasd:ElementName>
        <rasd:InstanceID>5</rasd:InstanceID>
        <rasd:ResourceSubType>VmxNet3</rasd:ResourceSubType>
        <rasd:ResourceType>10</rasd:ResourceType>
      </Item>
    </VirtualHardwareSection>
  </VirtualSystem>
</Envelope>
"""


def ova(vmdk: Path, kapazitaet: int, version: str, ziel: Path) -> None:
    """OVA = tar mit Beschreibung, Prüfsummen und Platte, in dieser Reihenfolge."""
    name = ziel.stem
    beschreibung = vmdk.with_name(f"{name}.ovf")
    beschreibung.write_text(OVF.format(platte=f"{name}.vmdk", groesse=vmdk.stat().st_size, kapazitaet=kapazitaet,
                                       version=version, kerne=KERNE, speicher=SPEICHER), encoding="utf-8")
    manifest = vmdk.with_name(f"{name}.mf")
    summen = []
    for datei, im_archiv in ((beschreibung, beschreibung.name), (vmdk, f"{name}.vmdk")):
        with datei.open("rb") as f:
            summen.append(f"SHA256({im_archiv})= {hashlib.file_digest(f, 'sha256').hexdigest()}\n")
    manifest.write_text("".join(summen), encoding="utf-8")
    with tarfile.open(ziel, "w", format=tarfile.USTAR_FORMAT) as tar:
        for datei, im_archiv in ((beschreibung, beschreibung.name), (manifest, manifest.name), (vmdk, f"{name}.vmdk")):
            info = tar.gettarinfo(datei, arcname=im_archiv)
            info.uid = info.gid = info.mtime = 0
            info.uname = info.gname = ""
            info.mode = 0o644
            with datei.open("rb") as f:
                tar.addfile(info, f)


def umwandeln(quelle: Path, ziel: Path, version: str) -> list[Path]:
    def qemu_img(*teile: str) -> str:
        return subprocess.run(["qemu-img", *teile], check=True, stdout=subprocess.PIPE, text=True).stdout

    ziel.mkdir(parents=True, exist_ok=True)
    name = f"eduksx-suite-{version}-vm"
    kapazitaet = json.loads(qemu_img("info", "--output=json", str(quelle)))["virtual-size"]
    qcow2, vhdx, vmdk = ziel / f"{name}.qcow2", quelle.parent / f"{name}.vhdx", quelle.parent / f"{name}.vmdk"
    qemu_img("convert", "-O", "qcow2", "-c", str(quelle), str(qcow2))
    qemu_img("convert", "-O", "vhdx", "-o", "subformat=dynamic", str(quelle), str(vhdx))
    qemu_img("convert", "-O", "vmdk", "-o", "subformat=streamOptimized,adapter_type=lsilogic,compat6=on", str(quelle), str(vmdk))
    for platte in (qcow2, vhdx, vmdk):
        qemu_img("compare", str(quelle), str(platte))
    gezippt = ziel / f"{name}.vhdx.zip"
    with zipfile.ZipFile(gezippt, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        z.write(vhdx, vhdx.name)
    ova(vmdk, kapazitaet, version, ziel / f"{name}.ova")
    fertig = [qcow2, gezippt, ziel / f"{name}.ova"]
    for datei in fertig:
        if datei.stat().st_size >= GRENZE:
            raise SystemExit(f"✗ {datei.name} ist zu gross für ein GitHub-Release ({datei.stat().st_size / 1024**3:.1f} GB)")
        with datei.open("rb") as f:
            summe = hashlib.file_digest(f, "sha256").hexdigest()
        datei.with_name(datei.name + ".sha256").write_text(f"{summe}  {datei.name}\n", encoding="utf-8")
    return fertig


if __name__ == "__main__":
    for d in umwandeln(WURZEL / "dist/vm-bau/vorlage.qcow2", WURZEL / "dist/vm", (WURZEL / "VERSION").read_text(encoding="utf-8").strip()):
        print(f"✓ {d.relative_to(WURZEL)} ({d.stat().st_size // 1024**2} MB)")
