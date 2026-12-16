import json
import os
from unittest import TestCase, mock

from installer.calamares import host_storage


def node(path, kind="part", *, mounts=(), children=(), size=1024, ro=False):
    return {
        "path": path, "type": kind, "size": size, "ro": ro,
        "disk-seq": 1, "maj:min": "8:1", "start": 0,
        "mountpoints": mounts, "children": children,
    }


class HostStorageTest(TestCase):
    def test_shared_disk(self):
        partitions = [
            node("/dev/nvme1n1p1", mounts=["/boot"]),
            node("/dev/nvme1n1p2", children=[node("/dev/mapper/root", "crypt", mounts=["/", "/home"])]),
            node("/dev/nvme1n1p3", children=[node("/dev/mapper/open", "crypt")]),
            node("/dev/nvme1n1p4"),
            node("/dev/nvme1n1p5"),
        ]
        storage = host_storage.inventory([
            node("/dev/nvme1n1", "disk", children=partitions),
            node("/dev/nvme0n1", "disk", children=[node("/dev/nvme0n1p2", mounts=["[SWAP]"])]),
        ])
        self.assertEqual({path for path, info in storage.items() if not info["busy"]},
                         {"/dev/nvme1n1p4", "/dev/nvme1n1p5"})
        self.assertTrue(storage["/dev/nvme1n1"]["busy"])
        self.assertTrue(storage["/dev/nvme0n1"]["busy"])
        self.assertTrue(storage["/dev/nvme1n1"]["canPartition"])
        self.assertTrue(storage["/dev/nvme0n1"]["canPartition"])

    def test_whole_disk_in_use(self):
        storage = host_storage.inventory([
            node("/dev/vda", "disk", mounts=["/data"]),
            node("/dev/vdb", "disk", children=[node("/dev/mapper/volume", "crypt")]),
        ])
        self.assertFalse(storage["/dev/vda"]["canPartition"])
        self.assertFalse(storage["/dev/vdb"]["canPartition"])

    def test_capacity_not_device_name(self):
        storage = host_storage.inventory([
            node("/dev/nbd0", "disk", size=0),
            node("/dev/sda", "disk", size=0),
            node("/dev/nbd16", "disk"),
            node("/dev/vda", "disk", ro=True),
        ])
        self.assertEqual(set(storage), {"/dev/nbd16", "/dev/vda"})
        self.assertFalse(storage["/dev/nbd16"]["busy"])
        self.assertTrue(storage["/dev/vda"]["busy"])

    @mock.patch("installer.calamares.host_storage.scan")
    def test_recheck_before_partitioning(self, scan):
        disk = node("/dev/vda", "disk")
        scan.return_value = host_storage.inventory([disk])
        with mock.patch.dict(os.environ, WNIX_HOST_STORAGE=json.dumps(scan.return_value)):
            host_storage.verify()
            for change in [{"disk-seq": 2}, {"mountpoints": ["/data"]}, {"size": 0}]:
                scan.return_value = host_storage.inventory([disk | change])
                with self.assertRaisesRegex(RuntimeError, "Restart"):
                    host_storage.verify()

    def test_swap_belongs_to_target(self):
        hardware = '''  swapDevices =
    [ { device = "/dev/mapper/host"; }
      { device = "/dev/mapper/target"; }
    ];'''
        partitions = [
            {"claimed": False, "fs": "linuxswap", "device": "/dev/mapper/host"},
            {"claimed": True, "fs": "linuxswap", "luksMapperName": "target"},
        ]
        with mock.patch.dict(os.environ, WNIX_HOST_STORAGE="{}"):
            self.assertEqual(host_storage.target_swap(hardware, partitions),
                             '  swapDevices = [ { device = "/dev/mapper/target"; } ];')

    @mock.patch.dict(os.environ, clear=True)
    def test_live_media(self):
        with mock.patch.object(host_storage, "scan") as scan:
            host_storage.verify()
            scan.assert_not_called()
        hardware = '  swapDevices = [ { device = "/dev/vda1"; } ];'
        self.assertEqual(host_storage.target_swap(hardware, []), hardware)
