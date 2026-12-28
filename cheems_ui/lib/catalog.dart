import 'verified_quilt.dart';
import 'snapshot_fabric.dart';
import 'loader_revisions.dart';
import 'shader_pins.dart';
import 'loader_support.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

part 'snapshot_pins.dart';

const manifestUrl = 'https://piston-meta.mojang.com/mc/game/version_manifest_v2.json';
const runtimeVersion = GameVersion('1.21.1', 'release', '2024-08-08T12:24:45+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/0614beae96a61922fc396c3f51a5f9b46895ba6c/1.21.1.json', sha1: '0614beae96a61922fc396c3f51a5f9b46895ba6c');
const baselineVersions = [
  GameVersion('1.21.11', 'release', '2025-12-09T12:23:30+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/329d9cb105c6dcf4bcc8d429fdfc10aedcd931f6/1.21.11.json', sha1: '329d9cb105c6dcf4bcc8d429fdfc10aedcd931f6'),
  GameVersion('1.21.10', 'release', '2025-10-07T09:17:23+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/fffa94c19de0dc0f87857aa0a2396aa7bf7af467/1.21.10.json', sha1: 'fffa94c19de0dc0f87857aa0a2396aa7bf7af467'),
  GameVersion('1.21.9', 'release', '2025-09-30T11:58:43+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/4ba27661c5a0cbcebf3537664a230d7e755f93a5/1.21.9.json', sha1: '4ba27661c5a0cbcebf3537664a230d7e755f93a5'),
  GameVersion('1.21.8', 'release', '2025-07-17T12:04:02+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/dec5c35df2e6e062eee9ffa11bf29b0e5f975276/1.21.8.json', sha1: 'dec5c35df2e6e062eee9ffa11bf29b0e5f975276'),
  GameVersion('1.21.7', 'release', '2025-06-30T09:32:16+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/f676d8706d2b627a9aa9a0ea6b44baf120ff75f1/1.21.7.json', sha1: 'f676d8706d2b627a9aa9a0ea6b44baf120ff75f1'),
  GameVersion('1.21.6', 'release', '2025-06-17T11:10:28+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/e91252c0a54616b214789e28cf9369e6d7542299/1.21.6.json', sha1: 'e91252c0a54616b214789e28cf9369e6d7542299'),
  GameVersion('1.21.5', 'release', '2025-03-25T12:14:58+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/97bb3b1f875f48645afd2f7465e750f3b88d933b/1.21.5.json', sha1: '97bb3b1f875f48645afd2f7465e750f3b88d933b'),
  GameVersion('1.21.4', 'release', '2024-12-03T10:12:57+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/6f1ca0c2fb3997ffc5e2d14749ee63af8494fe24/1.21.4.json', sha1: '6f1ca0c2fb3997ffc5e2d14749ee63af8494fe24'),
  GameVersion('1.21.3', 'release', '2024-10-23T12:28:15+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/26bcfbf1516d9dbb89b7a3fa0d2475008364c4ce/1.21.3.json', sha1: '26bcfbf1516d9dbb89b7a3fa0d2475008364c4ce'),
  GameVersion('1.21.2', 'release', '2024-10-22T09:58:55+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/e49eba2522351aa8e4b6faa0c9dc59736bdbf87d/1.21.2.json', sha1: 'e49eba2522351aa8e4b6faa0c9dc59736bdbf87d'),
  runtimeVersion,
  GameVersion('1.21', 'release', '2024-06-13T08:24:03+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/9d51cc8f6371a3c148e14a37b84b4d1d8201f13b/1.21.json', sha1: '9d51cc8f6371a3c148e14a37b84b4d1d8201f13b'),
  GameVersion('1.20.6', 'release', '2024-04-29T12:40:45+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/2dc519044d7cb5037ac39182c2d0541d579c9f24/1.20.6.json', sha1: '2dc519044d7cb5037ac39182c2d0541d579c9f24'),
  GameVersion('1.20.5', 'release', '2024-04-23T11:54:12+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/3f88887bacb63f7793673982140f373dc9e2bced/1.20.5.json', sha1: '3f88887bacb63f7793673982140f373dc9e2bced'),
  GameVersion('1.20.4', 'release', '2023-12-07T12:56:20+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/e78eafd1b4933d55fbd233eaeadd1822a74444df/1.20.4.json', sha1: 'e78eafd1b4933d55fbd233eaeadd1822a74444df'),
  GameVersion('1.20.3', 'release', '2023-12-04T12:10:32+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/0775c70ed3b300a44689f5b7878db3b2a6b30927/1.20.3.json', sha1: '0775c70ed3b300a44689f5b7878db3b2a6b30927'),
  GameVersion('1.20.2', 'release', '2023-09-20T09:02:57+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/48f393eda4599034ca4426e83807284f56cfcc41/1.20.2.json', sha1: '48f393eda4599034ca4426e83807284f56cfcc41'),
  GameVersion('1.20.1', 'release', '2023-06-12T13:25:51+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/c91cc6917f624154c5984cfb19bf40bb84c43dcc/1.20.1.json', sha1: 'c91cc6917f624154c5984cfb19bf40bb84c43dcc'),
  GameVersion('1.20', 'release', '2023-06-02T08:36:17+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/ebff287d3958f7d960ae5e999072c884a6d2bc4d/1.20.json', sha1: 'ebff287d3958f7d960ae5e999072c884a6d2bc4d'),
  GameVersion('1.19.4', 'release', '2023-03-14T12:56:18+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/80b9c022266d16486271671283314994925c0ae9/1.19.4.json', sha1: '80b9c022266d16486271671283314994925c0ae9'),
  GameVersion('1.19.3', 'release', '2022-12-07T08:17:18+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/409e4249c4c42e6e6c37dac2cf6a35fc2110f602/1.19.3.json', sha1: '409e4249c4c42e6e6c37dac2cf6a35fc2110f602'),
  GameVersion('1.19.2', 'release', '2022-08-05T11:57:05+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/9ffd2bd611f007a11d9f1429f74b3d01bb8e84eb/1.19.2.json', sha1: '9ffd2bd611f007a11d9f1429f74b3d01bb8e84eb'),
  GameVersion('1.19.1', 'release', '2022-07-27T09:25:33+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/68a9d61fb59bdff45833070b0bd0cbf2aabb39a4/1.19.1.json', sha1: '68a9d61fb59bdff45833070b0bd0cbf2aabb39a4'),
  GameVersion('1.19', 'release', '2022-06-07T09:42:18+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/a78840abb2308ea20e02f1092dffc410b771379c/1.19.json', sha1: 'a78840abb2308ea20e02f1092dffc410b771379c'),
];

// Mojang release manifests, pinned by SHA-1. Catalogue presence is not a runtime guarantee.
const cachedVersions = [
  ...baselineVersions,
  GameVersion('26.4.1', 'release', '2026-12-17T14:36:40+00:00', url: 'https://piston-meta.mojang.com/v1/packages/2e78ccd27d8b41f8450ba452a9d47689ee544578/26.4.1.json', sha1: '2e78ccd27d8b41f8450ba452a9d47689ee544578'),
  GameVersion('26.4', 'release', '2026-12-08T09:55:40+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/faa9deba72f57f642c728de085bfbc83f7cbf159/26.4.json', sha1: 'faa9deba72f57f642c728de085bfbc83f7cbf159'),
  GameVersion('26.3', 'release', '2026-09-15T11:23:02+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/cf8ca75bcb68deb12823f203e90ee41e59c174ce/26.3.json', sha1: 'cf8ca75bcb68deb12823f203e90ee41e59c174ce'),
  GameVersion('26.2', 'release', '2026-06-16T12:03:33+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/25c509805d2bf017accf20292e2b4a6f503c184b/26.2.json', sha1: '25c509805d2bf017accf20292e2b4a6f503c184b'),
  GameVersion('26.1.2', 'release', '2026-04-09T10:12:23+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/cce4910c7b796db5ec8e8cb5a3835c2cc2707a91/26.1.2.json', sha1: 'cce4910c7b796db5ec8e8cb5a3835c2cc2707a91'),
  GameVersion('26.1.1', 'release', '2026-04-01T09:06:36+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/77aadca569bda2ed75dc2b2b08d533cf4d2a0a5f/26.1.1.json', sha1: '77aadca569bda2ed75dc2b2b08d533cf4d2a0a5f'),
  GameVersion('26.1', 'release', '2026-03-24T12:11:04+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/1fd51803240a08ec7769ebd7a10f0595901bca50/26.1.json', sha1: '1fd51803240a08ec7769ebd7a10f0595901bca50'),
  GameVersion('1.18.2', 'release', '2022-02-28T10:42:45+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/1a561f13f2d007d968f01636e726bbb5aabbf01f/1.18.2.json', sha1: '1a561f13f2d007d968f01636e726bbb5aabbf01f'),
  GameVersion('1.18.1', 'release', '2021-12-10T08:23:00+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/2acae2f1f84120846115c6e24810791cafa791d1/1.18.1.json', sha1: '2acae2f1f84120846115c6e24810791cafa791d1'),
  GameVersion('1.18', 'release', '2021-11-30T09:16:29+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/ec767156930dbb04a5aa5444e3a97b33c8a6ca41/1.18.json', sha1: 'ec767156930dbb04a5aa5444e3a97b33c8a6ca41'),
  GameVersion('1.17.1', 'release', '2021-07-06T12:01:34+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/e0e7ab5ed6f55bbd874ef95be3c9356d67e64b57/1.17.1.json', sha1: 'e0e7ab5ed6f55bbd874ef95be3c9356d67e64b57'),
  GameVersion('1.17', 'release', '2021-06-08T11:00:40+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/0d9ace8a2ecfd1f4c782786f4b985a499240ff12/1.17.json', sha1: '0d9ace8a2ecfd1f4c782786f4b985a499240ff12'),
  GameVersion('1.16.5', 'release', '2021-01-14T16:05:32+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/fba9f7833e858a1257d810d21a3a9e3c967f9077/1.16.5.json', sha1: 'fba9f7833e858a1257d810d21a3a9e3c967f9077'),
  GameVersion('1.16.4', 'release', '2020-10-29T15:49:37+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/596ad61fda7612d9edf8881cf81869276bdb7f82/1.16.4.json', sha1: '596ad61fda7612d9edf8881cf81869276bdb7f82'),
  GameVersion('1.16.3', 'release', '2020-09-10T13:42:37+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/6485dd131ef68c968041a9f6fd73094b027e42e1/1.16.3.json', sha1: '6485dd131ef68c968041a9f6fd73094b027e42e1'),
  GameVersion('1.16.2', 'release', '2020-08-11T10:13:46+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/998d9ef5770d05c20d760dc16cf85151f35009f2/1.16.2.json', sha1: '998d9ef5770d05c20d760dc16cf85151f35009f2'),
  GameVersion('1.16.1', 'release', '2020-06-24T10:31:40+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/54fa3af57d041d2771e66d390197b2c0288e697c/1.16.1.json', sha1: '54fa3af57d041d2771e66d390197b2c0288e697c'),
  GameVersion('1.16', 'release', '2020-06-23T16:20:52+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/e9d21d375f9c961f0e9731d4e463306d76e77c48/1.16.json', sha1: 'e9d21d375f9c961f0e9731d4e463306d76e77c48'),
  GameVersion('1.15.2', 'release', '2020-01-17T10:03:52+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/e9d0adb8f642abe422909ede50f651b2b58a3573/1.15.2.json', sha1: 'e9d0adb8f642abe422909ede50f651b2b58a3573'),
  GameVersion('1.15.1', 'release', '2019-12-16T10:29:47+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/18c3063de87ae126b4e017121219ba802be0755b/1.15.1.json', sha1: '18c3063de87ae126b4e017121219ba802be0755b'),
  GameVersion('1.15', 'release', '2019-12-09T13:13:38+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/833322370ab320e77717097082effe1d124d48bd/1.15.json', sha1: '833322370ab320e77717097082effe1d124d48bd'),
  GameVersion('1.14.4', 'release', '2019-07-19T09:25:47+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/be146d5f66a3627ed0a87c234c4d8dde8ab35098/1.14.4.json', sha1: 'be146d5f66a3627ed0a87c234c4d8dde8ab35098'),
  GameVersion('1.14.3', 'release', '2019-06-24T12:52:52+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/e21618620e02be5a14543d1d17ffdba941d09aa8/1.14.3.json', sha1: 'e21618620e02be5a14543d1d17ffdba941d09aa8'),
  GameVersion('1.14.2', 'release', '2019-05-27T11:48:25+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/83299b3bf3139ebd9ae5547b3144dcf68d4cb1fd/1.14.2.json', sha1: '83299b3bf3139ebd9ae5547b3144dcf68d4cb1fd'),
  GameVersion('1.14.1', 'release', '2019-05-13T11:10:12+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/183e49ba0fabb5ef8a304f8f5907fa887f40c466/1.14.1.json', sha1: '183e49ba0fabb5ef8a304f8f5907fa887f40c466'),
  GameVersion('1.14', 'release', '2019-04-23T14:52:44+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/0fd01dd81eaa451d3130b1cf025a10f129585b10/1.14.json', sha1: '0fd01dd81eaa451d3130b1cf025a10f129585b10'),
  GameVersion('1.13.2', 'release', '2018-10-22T11:41:07+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/fa3ddc22146c46bfeb0e9d322c6f83b937e25005/1.13.2.json', sha1: 'fa3ddc22146c46bfeb0e9d322c6f83b937e25005'),
  GameVersion('1.13.1', 'release', '2018-08-22T14:03:42+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/f37fe6f0912ddb7ac3e7d5201a73d56ce170a57f/1.13.1.json', sha1: 'f37fe6f0912ddb7ac3e7d5201a73d56ce170a57f'),
  GameVersion('1.13', 'release', '2018-07-18T15:11:46+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/c24c2fd37c8ca2e1c18721e2c77caf4d24c87f92/1.13.json', sha1: 'c24c2fd37c8ca2e1c18721e2c77caf4d24c87f92'),
  GameVersion('1.12.2', 'release', '2017-09-18T08:39:46+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/832d95b9f40699d4961394dcf6cf549e65f15dc5/1.12.2.json', sha1: '832d95b9f40699d4961394dcf6cf549e65f15dc5'),
  GameVersion('1.12.1', 'release', '2017-08-03T12:40:39+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/5b3e7d137ea360e1d418f0cf68de160acf93fbff/1.12.1.json', sha1: '5b3e7d137ea360e1d418f0cf68de160acf93fbff'),
  GameVersion('1.12', 'release', '2017-06-02T13:50:27+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/da76e0a25ffccf2765f9e86ce61c063e44b2183b/1.12.json', sha1: 'da76e0a25ffccf2765f9e86ce61c063e44b2183b'),
  GameVersion('1.11.2', 'release', '2016-12-21T09:29:12+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/fa3f6d94a9fad648ff97d18fd710997261a421e8/1.11.2.json', sha1: 'fa3f6d94a9fad648ff97d18fd710997261a421e8'),
  GameVersion('1.11.1', 'release', '2016-12-20T14:05:34+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/b244f9fc1721a2ac90b6e12220f5e40246d2c84d/1.11.1.json', sha1: 'b244f9fc1721a2ac90b6e12220f5e40246d2c84d'),
  GameVersion('1.11', 'release', '2016-11-14T14:34:40+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/935062464617c9904d20045065515cfd3f1b76d2/1.11.json', sha1: '935062464617c9904d20045065515cfd3f1b76d2'),
  GameVersion('1.10.2', 'release', '2016-06-23T09:17:32+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/819460dcabf1a2e41b0cf65d342b18ad8dc12281/1.10.2.json', sha1: '819460dcabf1a2e41b0cf65d342b18ad8dc12281'),
  GameVersion('1.10.1', 'release', '2016-06-22T10:13:22+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/9c23be6c5a48ab7dc7698586b5d7177fff4b441a/1.10.1.json', sha1: '9c23be6c5a48ab7dc7698586b5d7177fff4b441a'),
  GameVersion('1.10', 'release', '2016-06-08T13:06:18+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/a827abf9c022a08ed9c4c7807a8c1b7f2f05deca/1.10.json', sha1: 'a827abf9c022a08ed9c4c7807a8c1b7f2f05deca'),
  GameVersion('1.9.4', 'release', '2016-05-10T10:17:16+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/b1a314ce2b67b3639bd6407ddcd549ce236de6f6/1.9.4.json', sha1: 'b1a314ce2b67b3639bd6407ddcd549ce236de6f6'),
  GameVersion('1.9.3', 'release', '2016-05-10T08:33:35+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/4d37195227760207d397224c509ded4b0c68ea37/1.9.3.json', sha1: '4d37195227760207d397224c509ded4b0c68ea37'),
  GameVersion('1.9.2', 'release', '2016-03-30T15:23:55+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/9623ca73a57c6d183a28513c894c2337cfe65995/1.9.2.json', sha1: '9623ca73a57c6d183a28513c894c2337cfe65995'),
  GameVersion('1.9.1', 'release', '2016-03-30T13:43:07+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/fdca0cf4bdab9959fce30413202a00a1bce35be5/1.9.1.json', sha1: 'fdca0cf4bdab9959fce30413202a00a1bce35be5'),
  GameVersion('1.9', 'release', '2016-02-29T13:49:54+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/9178828493e41a24452841039710f05728c466d6/1.9.json', sha1: '9178828493e41a24452841039710f05728c466d6'),
  GameVersion('1.8.9', 'release', '2015-12-03T09:24:39+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/d546f1707a3f2b7d034eece5ea2e311eda875787/1.8.9.json', sha1: 'd546f1707a3f2b7d034eece5ea2e311eda875787'),
  GameVersion('1.8.8', 'release', '2015-07-27T10:31:28+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/690172f1227e1c1d2fa8fceadd0f578f7851a69e/1.8.8.json', sha1: '690172f1227e1c1d2fa8fceadd0f578f7851a69e'),
  GameVersion('1.8.7', 'release', '2015-06-05T10:10:44+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/7152f102903cd3ce7514d84c8ac98efecac30839/1.8.7.json', sha1: '7152f102903cd3ce7514d84c8ac98efecac30839'),
  GameVersion('1.8.6', 'release', '2015-05-25T10:31:19+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/acccbb056a3e8f3086c4614974fb3a894317853a/1.8.6.json', sha1: 'acccbb056a3e8f3086c4614974fb3a894317853a'),
  GameVersion('1.8.5', 'release', '2015-05-22T11:15:28+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/16da5f5be7478f3602c25182a90f2057ba2f60d8/1.8.5.json', sha1: '16da5f5be7478f3602c25182a90f2057ba2f60d8'),
  GameVersion('1.8.4', 'release', '2015-04-17T11:37:50+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/043b84efde9fc25d849e979329c03101ac9b7795/1.8.4.json', sha1: '043b84efde9fc25d849e979329c03101ac9b7795'),
  GameVersion('1.8.3', 'release', '2015-02-20T14:00:09+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/413ad8fdcf8f29f4f1c2b4425aa0dade00f75dd4/1.8.3.json', sha1: '413ad8fdcf8f29f4f1c2b4425aa0dade00f75dd4'),
  GameVersion('1.8.2', 'release', '2015-02-19T15:47:29+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/1e35829856a71261f5a7b2b3a83012c7434b2203/1.8.2.json', sha1: '1e35829856a71261f5a7b2b3a83012c7434b2203'),
  GameVersion('1.8.1', 'release', '2014-11-24T14:13:31+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/62f9f77f67fd7d6c92cfae57cecd445be14ccd4e/1.8.1.json', sha1: '62f9f77f67fd7d6c92cfae57cecd445be14ccd4e'),
  GameVersion('1.8', 'release', '2014-09-02T08:24:35+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/9eb165eef46294062d8698c8a78e8ac914949e7a/1.8.json', sha1: '9eb165eef46294062d8698c8a78e8ac914949e7a'),
  GameVersion('1.7.10', 'release', '2014-05-14T17:29:23+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/ed5d8789ed29872ea2ef1c348302b0c55e3f3468/1.7.10.json', sha1: 'ed5d8789ed29872ea2ef1c348302b0c55e3f3468'),
  GameVersion('1.7.9', 'release', '2014-04-14T13:29:23+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/5579bc9e25a9bb5e3187a2570693a0c6658edce4/1.7.9.json', sha1: '5579bc9e25a9bb5e3187a2570693a0c6658edce4'),
  GameVersion('1.7.8', 'release', '2014-04-09T07:58:16+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/03d8e2e1c192d48ffc406cb7a483861cf26dfe25/1.7.8.json', sha1: '03d8e2e1c192d48ffc406cb7a483861cf26dfe25'),
  GameVersion('1.7.7', 'release', '2014-04-09T07:52:16+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/47e228263557da73d0e2be803e5d83e5b246ae75/1.7.7.json', sha1: '47e228263557da73d0e2be803e5d83e5b246ae75'),
  GameVersion('1.7.6', 'release', '2014-04-09T07:52:06+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/b6dd3e6496ad415f0c57867dea1f97710d5f184c/1.7.6.json', sha1: 'b6dd3e6496ad415f0c57867dea1f97710d5f184c'),
  GameVersion('1.7.5', 'release', '2014-02-26T09:22:17+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/4afb628501a6a206b80a47ab4f29ea6b98caac90/1.7.5.json', sha1: '4afb628501a6a206b80a47ab4f29ea6b98caac90'),
  GameVersion('1.7.4', 'release', '2013-12-09T12:28:10+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/5db9d89cb6b89573384f324aa585b4c99525b37a/1.7.4.json', sha1: '5db9d89cb6b89573384f324aa585b4c99525b37a'),
  GameVersion('1.7.3', 'release', '2013-12-06T13:55:34+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/cd133f90b7e339c50b3cdce64188a51469c6a128/1.7.3.json', sha1: 'cd133f90b7e339c50b3cdce64188a51469c6a128'),
  GameVersion('1.7.2', 'release', '2013-10-25T13:00:00+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/c2e8ecbf355760a74c93d7210767fa043d53f27c/1.7.2.json', sha1: 'c2e8ecbf355760a74c93d7210767fa043d53f27c'),
  GameVersion('1.6.4', 'release', '2013-09-19T15:52:37+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/b71bae449192fbbe1582ff32fb3765edf0b9b0a8/1.6.4.json', sha1: 'b71bae449192fbbe1582ff32fb3765edf0b9b0a8'),
  GameVersion('1.6.2', 'release', '2013-07-05T13:09:02+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/c0729761bf65dc58138ce508645dba1442fa78b8/1.6.2.json', sha1: 'c0729761bf65dc58138ce508645dba1442fa78b8'),
  GameVersion('1.6.1', 'release', '2013-06-28T14:48:41+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/7fd8e0c76f62813eb0465e31bb74b160c01472d6/1.6.1.json', sha1: '7fd8e0c76f62813eb0465e31bb74b160c01472d6'),
  GameVersion('1.5.2', 'release', '2013-04-25T15:45:00+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/924a2dcd8bdc31f8e9d36229811c298b3537bbc7/1.5.2.json', sha1: '924a2dcd8bdc31f8e9d36229811c298b3537bbc7'),
  GameVersion('1.5.1', 'release', '2013-03-20T10:00:00+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/3c514114d9c2a3ea78f72c4f9fb4eeb56747135a/1.5.1.json', sha1: '3c514114d9c2a3ea78f72c4f9fb4eeb56747135a'),
  GameVersion('1.4.7', 'release', '2012-12-27T22:00:00+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/7aa8e9aeacf4e1076bfd81c096f78de9b883ebe6/1.4.7.json', sha1: '7aa8e9aeacf4e1076bfd81c096f78de9b883ebe6'),
  GameVersion('1.4.6', 'release', '2012-12-19T22:00:00+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/09832797138da79745ade734da775f44c254066b/1.4.6.json', sha1: '09832797138da79745ade734da775f44c254066b'),
  GameVersion('1.4.5', 'release', '2012-12-19T22:00:00+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/d64a902a48a6a618f9a0a82c183be454e7a1f23b/1.4.5.json', sha1: 'd64a902a48a6a618f9a0a82c183be454e7a1f23b'),
  GameVersion('1.4.4', 'release', '2012-12-13T22:00:00+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/f7de827181036b09444abb6b64c1fcc663b8e98e/1.4.4.json', sha1: 'f7de827181036b09444abb6b64c1fcc663b8e98e'),
  GameVersion('1.4.2', 'release', '2012-11-24T22:00:00+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/2fd77aa19aba2860bbf4c1fd9f84f232703dd287/1.4.2.json', sha1: '2fd77aa19aba2860bbf4c1fd9f84f232703dd287'),
  GameVersion('1.3.2', 'release', '2012-08-15T22:00:00+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/598eedd6f67db4aefbae6ed119029e3d7373ecf5/1.3.2.json', sha1: '598eedd6f67db4aefbae6ed119029e3d7373ecf5'),
  GameVersion('1.3.1', 'release', '2012-07-31T22:00:00+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/637aa8466c4dac462b88682caaf753290f37798f/1.3.1.json', sha1: '637aa8466c4dac462b88682caaf753290f37798f'),
  GameVersion('1.2.5', 'release', '2012-03-29T22:00:00+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/5158765caf1ca14958cb6c45d52c8e09ed9b046c/1.2.5.json', sha1: '5158765caf1ca14958cb6c45d52c8e09ed9b046c'),
  GameVersion('1.2.4', 'release', '2012-03-21T22:00:00+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/69a67fcf11ed1298c6b43a00d64461908a318749/1.2.4.json', sha1: '69a67fcf11ed1298c6b43a00d64461908a318749'),
  GameVersion('1.2.3', 'release', '2012-03-01T22:00:00+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/2f7eaec33e3017a413c677eefa59df2e5919e536/1.2.3.json', sha1: '2f7eaec33e3017a413c677eefa59df2e5919e536'),
  GameVersion('1.2.2', 'release', '2012-02-29T22:00:01+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/4e2e449ba0b8b5da7055f0decea1a3257b282f17/1.2.2.json', sha1: '4e2e449ba0b8b5da7055f0decea1a3257b282f17'),
  GameVersion('1.2.1', 'release', '2012-02-29T22:00:00+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/1a45c035ebb969dbac4e0c39582e974ad7f74a9e/1.2.1.json', sha1: '1a45c035ebb969dbac4e0c39582e974ad7f74a9e'),
  GameVersion('1.1', 'release', '2012-01-11T22:00:00+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/c0cb9368dbdbb1e8dbcb9363a28d8da74cf6fc5e/1.1.json', sha1: 'c0cb9368dbdbb1e8dbcb9363a28d8da74cf6fc5e'),
  GameVersion('1.0', 'release', '2011-11-17T22:00:00+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/75062586b830dd5160f13f1c9130eb365e01f1b9/1.0.json', sha1: '75062586b830dd5160f13f1c9130eb365e01f1b9'),
];
const java25Games = java25Profiles;
const historicalGames = <String>{...wrapperProfiles, ...rubyProfiles, ...classicProfiles, ...historicalMainProfiles};
const legacyWindowGames = <String>{...lwjgl2Profiles, ...historicalGames};
const compatibilityGames = <String>{...fixedProfiles, ...bindingsProfiles, ...legacyWindowGames};
const allVersions = [...cachedVersions, ...archivePins];
final byVersionId = Map<String,GameVersion>.unmodifiable({for(final v in allVersions) v.id:v});

// Mojang calls these snapshots. Dates alone also match unrelated April releases.
const aprilGames = {
  '26w14a':'2026 愚人节', '25w14craftmine':'合成世界', '24w14potato':'毒马铃薯',
  '23w13a_or_b':'投票更新', '22w13oneblockatatime':'一次一个方块',
  '20w14infinite':'无限维度', '3D Shareware v1.34':'3D 共享软件',
  '1.RV-Pre1':'潮流更新', '15w14a':'爱与拥抱',
};
enum ReleaseGroup {
  release('正式版'), weekly('快照'), april('愚人节'), preview('预发布'), beta('远古 Beta'), alpha('远古 Alpha'), all('全部');
  const ReleaseGroup(this.label);
  final String label;
}

final _weekly = RegExp(r'^[0-9]{2}w[0-9]{2}[a-z]$|[-]snapshot-[0-9]+$');
ReleaseGroup groupOf(GameVersion v) {
  if(v.kind=='old_alpha') return ReleaseGroup.alpha;
  if(v.kind=='old_beta') return ReleaseGroup.beta;
  if(v.kind != 'snapshot') return ReleaseGroup.release;
  if(aprilGames.containsKey(v.id)) return ReleaseGroup.april;
  return _weekly.hasMatch(v.id) ? ReleaseGroup.weekly : ReleaseGroup.preview;
}

const olderFabric = <String>{'1.18.2', '1.18.1', '1.18', '1.17.1', '1.17', '1.16.5', '1.16.4', '1.16.3', '1.16.2', '1.16.1', '1.16', '1.15.2', '1.15.1', '1.15', '1.14.4', '1.14.3', '1.14.2', '1.14.1', '1.14'};
const olderQuilt = <String>{'1.18.2', '1.18.1', '1.18', '1.17.1', '1.17', '1.16.5', '1.16.4', '1.16.3', '1.16.2', '1.16.1', '1.16', '1.15.2', '1.15.1', '1.15', '1.14.4'};
final standaloneVersions = Set<String>.unmodifiable([
  ...regularProfiles, ...modernProfiles, ...compatibilityGames, ...java25Games,
]);

String? runtimeGap(String game) {
  if (standaloneVersions.contains(game)) return null;
  if (game.startsWith('26.')) return '新版图形接口待适配';
  return '早期资源和启动参数待适配';
}
const loaders = {'fabric':'Fabric 0.16.14', 'quilt':'Quilt 0.28.1'};

// Profile names and loader versions are checked against the pinned installer recipes.
const forgeLoaders = <String,Map<String,String>>{
  '1.14.2': {'forge':'Forge 26.0.63'},
  '1.14.3': {'forge':'Forge 27.0.60'},
  '1.14.4': {'forge':'Forge 28.2.30'},
  '1.15': {'forge':'Forge 29.0.4'},
  '1.15.1': {'forge':'Forge 30.0.51'},
  '1.15.2': {'forge':'Forge 31.2.62'},
  '1.16.1': {'forge':'Forge 32.0.108'},
  '1.16.2': {'forge':'Forge 33.0.61'},
  '1.16.3': {'forge':'Forge 34.1.42'},
  '1.16.4': {'forge':'Forge 35.1.37'},
  '1.17.1': {'forge':'Forge 37.1.1'},
  '1.18': {'forge':'Forge 38.0.17'},
  '1.18.1': {'forge':'Forge 39.1.2'},
  '1.13.2': {'forge':'Forge 25.0.223'},
  '1.16.5': {'forge':'Forge 36.2.42'},
  '1.18.2': {'forge':'Forge 40.3.12'},
  '1.19': {'forge':'Forge 41.1.0'},
  '1.19.1': {'forge':'Forge 42.0.9'},
  '1.19.2': {'forge':'Forge 43.4.0'},
  '1.19.3': {'forge':'Forge 44.1.0'},
  '1.19.4': {'forge':'Forge 45.4.0'},
  '1.20': {'forge':'Forge 46.0.14'},
  '1.20.1': {'forge':'Forge 47.4.0', 'neoforge':'NeoForge 47.1.106'},
  '1.20.2': {'forge':'Forge 48.1.0', 'neoforge':'NeoForge 20.2.93'},
  '1.20.3': {'forge':'Forge 49.0.2', 'neoforge':'NeoForge 20.3.8-beta'},
  '1.20.4': {'forge':'Forge 49.2.13', 'neoforge':'NeoForge 20.4.253'},
  '1.20.5': {'neoforge':'NeoForge 20.5.21-beta'},
  '1.20.6': {'forge':'Forge 50.2.14', 'neoforge':'NeoForge 20.6.144'},
  '1.21': {'forge':'Forge 51.0.33', 'neoforge':'NeoForge 21.0.167'},
  '1.21.1': {'forge':'Forge 52.1.20', 'neoforge':'NeoForge 21.1.172'},
  '1.21.10': {'forge':'Forge 60.1.18', 'neoforge':'NeoForge 21.10.64'},
  '1.21.11': {'forge':'Forge 61.2.4', 'neoforge':'NeoForge 21.11.48'},
  '1.21.2': {'neoforge':'NeoForge 21.2.1-beta'},
  '1.21.3': {'forge':'Forge 53.1.16', 'neoforge':'NeoForge 21.3.100'},
  '1.21.4': {'forge':'Forge 54.1.22', 'neoforge':'NeoForge 21.4.161'},
  '1.21.5': {'forge':'Forge 55.1.18', 'neoforge':'NeoForge 21.5.101'},
  '1.21.6': {'forge':'Forge 56.0.9', 'neoforge':'NeoForge 21.6.20-beta'},
  '1.21.7': {'forge':'Forge 57.0.3', 'neoforge':'NeoForge 21.7.25-beta'},
  '1.21.8': {'forge':'Forge 58.1.26', 'neoforge':'NeoForge 21.8.57'},
  '1.21.9': {'forge':'Forge 59.0.5', 'neoforge':'NeoForge 21.9.16-beta'},
};
bool modernFabric(String game) => const {'1.21.6','1.21.7','1.21.8','1.21.9','1.21.10','1.21.11'}.contains(game);
const liteVersions = {
  '1.10':'1.10-SNAPSHOT',
  '1.10.2':'1.10.2',
  '1.11':'1.11-SNAPSHOT',
  '1.11.2':'1.11.2-SNAPSHOT',
  '1.12':'1.12-SNAPSHOT',
  '1.12.1':'1.12.1-SNAPSHOT',
  '1.12.2':'1.12.2-SNAPSHOT',
  '1.8':'1.8',
  '1.8.9':'1.8.9-SNAPSHOT',
  '1.9':'1.9-SNAPSHOT',
  '1.9.4':'1.9.4',
};
// Standalone OptiFine has its own instance, never an eligible Mod import target.
Map<String,String> launchTargets(String game) => {
  ...loadersFor(game),
  if(shaderInstallers.containsKey(game)) 'optifine':'OptiFine · 独立光影',
};

Map<String,String> loadersFor(String game) {
  if (!standaloneVersions.contains(game)) return {};
  final release = byVersionId[game]?.kind == 'release';
  // These are independent client namespaces. A Calamus mapping must not
  // shadow Forge, ordinary Fabric, LiteLoader, or the Legacy Fabric mapping.
  return {
    if (java25Games.contains(game) || snapshotMappings.containsKey(game))
      'fabric':'Fabric 0.20.1'
    else if (release) ...{
      if (compatibilityGames.contains(game)) ...{
        if (olderFabric.contains(game)) 'fabric':loaders['fabric']!,
        if (olderQuilt.contains(game)) 'quilt':loaders['quilt']!,
      } else ...{
        ...loaders,
        if (modernFabric(game)) 'fabric':'Fabric 0.18.4',
      },
      ...?forgeLoaders[game],
      if (legacyMappings.containsKey(game) && !historicalMainProfiles.contains(game))
        'legacyfabric':'Legacy Fabric 0.16.14',
      if (game=='1.7.10') 'forge':'Forge 10.13.4.1614-1.7.10',
      if (game=='1.8.9') 'forge':'Forge 11.15.1.2318-1.8.9',
      if (game=='1.12.2') 'forge':'Forge 14.23.5.2860',
      if (liteVersions.containsKey(game)) 'liteloader':'LiteLoader ${liteVersions[game]}',
    },
    if (quiltProfiles25.containsKey(game))
      'quilt':'Quilt ${quiltProfiles25[game]!.first}',
    if (ornitheMappings.containsKey(game)) 'ornithe':'Ornithe 0.16.14',
    if (release && historicalMainProfiles.contains(game) && legacyMappings.containsKey(game))
      'legacyfabric':'Legacy Fabric 0.16.14',
  };
}

// Some GLES drivers produce a broken title screen with the 1.21.6+ GUI pipeline.
const graphicsPreview = <String>{'1.21.6','1.21.7','1.21.8','1.21.9','1.21.10','1.21.11'};

List<GameVersion> displayedReleases(List<GameVersion> versions, String query) {
  final key = query.trim().toLowerCase();
  final matches = versions.where((v) => v.id.toLowerCase().contains(key) ||
      (aprilGames[v.id] ?? '').contains(key)).toList();
  // Compatibility warnings belong on the row, never in the sort order.
  final dates = {for (final v in matches)
    v.id: DateTime.tryParse(v.releaseTime)?.millisecondsSinceEpoch ?? 0};
  matches.sort((a,b) {
    final exactA = a.id.toLowerCase() == key;
    final exactB = b.id.toLowerCase() == key;
    if (exactA != exactB) return exactA ? -1 : 1;
    final byDate = dates[b.id]!.compareTo(dates[a.id]!);
    return byDate != 0 ? byDate : a.id.compareTo(b.id);
  });
  return matches;
}

class GameVersion {
  final String id, kind, releaseTime, url, sha1;
  const GameVersion(this.id, this.kind, this.releaseTime, {this.url = '', this.sha1 = ''});
  factory GameVersion.fromJson(Map<String, dynamic> json) => GameVersion(
    json['id'] as String, json['type'] as String, json['releaseTime'] as String, url: json['url'] as String? ?? '', sha1: json['sha1'] as String? ?? '');
}
class Catalog {
  final String release, snapshot;
  final List<GameVersion> versions;
  const Catalog(this.release, this.snapshot, this.versions);
  factory Catalog.parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    final latest = json['latest'] as Map<String, dynamic>;
    return Catalog(latest['release'] as String, latest['snapshot'] as String,
      (json['versions'] as List).map((v) => GameVersion.fromJson(v as Map<String, dynamic>)).toList());
  }
  List<GameVersion> search(String query, bool releasesOnly) => versions.where((v) =>
    (!releasesOnly || v.kind == 'release') && v.id.toLowerCase().contains(query.trim().toLowerCase())).toList();
}
Future<Catalog> fetchCatalog() async {
  final client = http.Client();
  try {
    final response = await client.get(Uri.parse(manifestUrl)).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) throw Exception('HTTP ${response.statusCode}');
    return Catalog.parse(response.body);
  } finally { client.close(); }
}

// The first revision preserves the previously tested launch recipe.
List<String> loaderVersions(String game, String loader) {
  final base = loadersFor(game)[loader];
  if (base == null) return const [];
  if (loader=='quilt' && quiltProfiles25.containsKey(game)) return quiltProfiles25[game]!;
  if (loader=='fabric' && (java25Games.contains(game) || snapshotMappings.containsKey(game))) return const ['0.20.1','0.20.0','0.19.5'];
  if (loader=='legacyfabric' || loader=='ornithe') return const ['0.16.14','0.18.4'];
  return [
    base.split(' ').last,
    if (loader == 'fabric') ...[
      if (!modernFabric(game)) '0.18.4',
      for (final v in fabricRevisions)
        if (!modernFabric(game) || v.startsWith('0.20.') ||
            v.startsWith('0.19.') || v == '0.18.6' || v == '0.18.5') v,
    ] else if (loader == 'quilt')
      ...quiltRevisions
    else
      ...?additionalForgeVersions['$game-$loader'],
  ];
}

String loaderLabel(String game, String loader, String revision) {
  final base = launchTargets(game)[loader];
  if (base == null) return '原版';
  return revision.isEmpty ? base : '${base.substring(0, base.lastIndexOf(' '))} $revision';
}
