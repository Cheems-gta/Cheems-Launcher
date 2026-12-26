import 'verified_quilt.dart';
import 'snapshot_fabric.dart';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'forge.dart';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'game_launch_plan.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'catalog.dart';
import 'loader_support.dart';
import 'historical_profile.dart';

// Keep the switch and remembered revision atomic in the same per-game preference.
// A paused loader must never contribute a classpath or revision to a vanilla launch.
({String loader, String revision, bool enabled}) loaderChoice(SharedPreferences prefs, String game) {
  const empty = (loader: '', revision: '', enabled: false);
  final key = prefs.getString('cheems.loader.$game') ??
      (game == '1.21.1' && prefs.getBool('cheems.1.21.1.fabric') == true ? 'fabric' : '');
  final paused = key.startsWith('off:');
  final parts = (paused ? key.substring(4) : key).split('@');
  if (parts.length > 2 || !launchTargets(game).containsKey(parts.first)) return empty;
  if (parts.length == 2 && !loaderVersions(game, parts.first).contains(parts.last)) return empty;
  return (loader: parts.first, revision: parts.length == 2 ? parts.last : '', enabled: !paused);
}

String activeLoader(SharedPreferences prefs, String game) {
  final saved = loaderChoice(prefs, game);
  return saved.enabled ? saved.loader : '';
}

String activeRevision(SharedPreferences prefs, String game) {
  final saved = loaderChoice(prefs, game);
  return saved.enabled ? saved.revision : '';
}

Future<bool> saveLoader(SharedPreferences prefs, String game, String loader, {String? revision}) async {
  final previous = loaderChoice(prefs, game);
  final choice = revision ?? (loader == previous.loader ? previous.revision : '');
  if (choice.isNotEmpty && !loaderVersions(game,loader).contains(choice)) {
    throw const LaunchPlanFailure('没有对应的加载器版本');
  }
  if (!standaloneVersions.contains(game) || (loader.isNotEmpty && !launchTargets(game).containsKey(loader))) {
    throw const LaunchPlanFailure('不支持此游戏实例');
  }
  String encode(String id, String build) => build.isEmpty ? id : '$id@$build';
  final value = loader.isEmpty && previous.loader.isNotEmpty
      ? 'off:${encode(previous.loader, previous.revision)}' : encode(loader, choice);
  return prefs.setString('cheems.loader.$game', value);
}

typedef Library = (String, int, String);

// Common artifacts from the launcher profiles. Version-specific mappings below.
// https://meta.fabricmc.net/v2/versions/loader/1.21.1/0.16.14/profile/json
const fabricLibraries = <Library>[
  ('org/ow2/asm/asm/9.8/asm-9.8.jar', 126113,
   '876eab6a83daecad5ca67eb9fcabb063c97b5aeb8cf1fca7a989ecde17522051'),
  ('org/ow2/asm/asm-analysis/9.8/asm-analysis-9.8.jar', 35151,
   'e640732fbcd3c6271925a504f125e38384688f4dfbbf92c8622dfcee0d09edb9'),
  ('org/ow2/asm/asm-commons/9.8/asm-commons-9.8.jar', 73498,
   '3301a1c1cb4c59fcc5292648dac1d7c5aed4c0f067dfbe88873b8cdfe77404f4'),
  ('org/ow2/asm/asm-tree/9.8/asm-tree-9.8.jar', 51934,
   '14b7880cb7c85eed101e2710432fc3ffb83275532a6a894dc4c4095d49ad59f1'),
  ('org/ow2/asm/asm-util/9.8/asm-util-9.8.jar', 94559,
   '8ba0460ecb28fd0e2980e5f3ef3433a513a457bc077f81a53bdc75b587a08d15'),
  ('net/fabricmc/sponge-mixin/0.15.5+mixin.0.8.7/sponge-mixin-0.15.5+mixin.0.8.7.jar', 1499194,
   '01dd2b778ed5283bce6b6b07d9690d86d956b17a7103efafad47073db1599584'),
  ('net/fabricmc/fabric-loader/0.16.14/fabric-loader-0.16.14.jar', 1416842,
   '9ed7b7f4197153ad97d71b4b9cd9148989e8f0c600934b035ce45f3ef003efc0'),
];

// https://meta.fabricmc.net/v2/versions/loader/1.21.11/0.18.4/profile/json
const currentFabricLibraries = <Library>[
  ('org/ow2/asm/asm/9.9/asm-9.9.jar', 126122,
    '03d99a74ad1ee5c71334ef67437f4ef4fe3488caa7c96d8645abc73c8e2017d4'),
  ('org/ow2/asm/asm-analysis/9.9/asm-analysis-9.9.jar', 35149,
    '6a15d28e8bd29ba4fd5bca4baf9b50e8fba2d7b51fbf78cfa0c875a7214c678b'),
  ('org/ow2/asm/asm-commons/9.9/asm-commons-9.9.jar', 74348,
    'db2f6f26150bbe7c126606b4a1151836bcc22a1e05a423b3585698bece995ff8'),
  ('org/ow2/asm/asm-tree/9.9/asm-tree-9.9.jar', 51947,
    '42178f3775c9c63f9e5e1446747d29b4eca4d91bd6e75e5c43cfa372a47d38c6'),
  ('org/ow2/asm/asm-util/9.9/asm-util-9.9.jar', 94565,
    '3842e13cfe324ee9ab7cdc4914be9943541ead397c17e26daf0b8a755bede717'),
  ('net/fabricmc/sponge-mixin/0.17.0+mixin.0.8.7/sponge-mixin-0.17.0+mixin.0.8.7.jar', 1505269,
    'e7889fcd185e4199052dcbcf0fe2128581cbf8630aea7feb37429667b1ba49a9'),
  ('net/fabricmc/fabric-loader/0.18.4/fabric-loader-0.18.4.jar', 1944518,
    'ea300b841949a290641db8c137e3da205462a089a7472d8f1657179fd23bcf4a'),
];

// https://meta.quiltmc.org/v3/versions/loader/1.21.1/0.28.1/profile/json
const quiltLibraries = <Library>[
  ('net/fabricmc/sponge-mixin/0.15.4+mixin.0.8.7/sponge-mixin-0.15.4+mixin.0.8.7.jar', 1494834,
    '4631f67da980ae2ac9e6e285a7df4680645e2f37a6a14acc775f97982162c2a2'),
  ('org/quiltmc/quilt-json5/1.0.4+final/quilt-json5-1.0.4+final.jar', 25897,
    'c07d781820af7dc304de7c7fda9c4dd9c479851d451b1cb473851d6af226ac37'),
  ('org/ow2/asm/asm/9.7.1/asm-9.7.1.jar', 126093,
    '8cadd43ac5eb6d09de05faecca38b917a040bb9139c7edeb4cc81c740b713281'),
  ('org/ow2/asm/asm-analysis/9.7.1/asm-analysis-9.7.1.jar', 35126,
    '85b29371884ba31bb76edf22323c2c24e172c3267a67152eba3d1ccc2e041ef2'),
  ('org/ow2/asm/asm-commons/9.7.1/asm-commons-9.7.1.jar', 73459,
    '9a579b54d292ad9be171d4313fd4739c635592c2b5ac3a459bbd1049cddec6a0'),
  ('org/ow2/asm/asm-tree/9.7.1/asm-tree-9.7.1.jar', 51939,
    '9929881f59eb6b840e86d54570c77b59ce721d104e6dfd7a40978991c2d3b41f'),
  ('org/ow2/asm/asm-util/9.7.1/asm-util-9.7.1.jar', 94519,
    'f885be71b5c90556f5f1ad1c4f9276b29b96057c497d46666fe4ddbec3cb43c6'),
  ('org/quiltmc/quilt-config/1.3.1/quilt-config-1.3.1.jar', 155315,
    'f91ed67bfff06aba7820b758304edaeb613f2939df3045a60252ce6085dd4617'),
  ('org/quiltmc/quilt-loader/0.28.1/quilt-loader-0.28.1.jar', 2507287,
    'cb07f11baee9939e74052ff57a9ae3e329ab292411bd6c28e96971051c839a30'),
];

const intermediary = <String,Library>{
  ...snapshotMappings,
  '1.18.2': ('net/fabricmc/intermediary/1.18.2/intermediary-1.18.2.jar', 481558, 'c81ff5f544881baa84eb5b04720805bb9fed40494715688fc881655cdf4b352e'),
  '1.18.1': ('net/fabricmc/intermediary/1.18.1/intermediary-1.18.1.jar', 473455, '290af99ea3d9d2c1cd0dfeb3620f521b7de655bcd2474ca1b13bdafdd513dfe5'),
  '1.18': ('net/fabricmc/intermediary/1.18/intermediary-1.18.jar', 473381, 'd25ddef8d9bccd87857e8f59897d42097a9b4cc04cba126c2c0125df36fe4ac2'),
  '1.17.1': ('net/fabricmc/intermediary/1.17.1/intermediary-1.17.1.jar', 458307, '5e2c014969682e99b5d0b79c8f2eeb7ae204703e3f51c7cc2d6b19f548647080'),
  '1.17': ('net/fabricmc/intermediary/1.17/intermediary-1.17.jar', 457598, '87da075b93bfdaa21d5d09b980d468d25a808c59a79b2a12030a71e3c79639ec'),
  '1.16.5': ('net/fabricmc/intermediary/1.16.5/intermediary-1.16.5.jar', 406376, '81ce6ae1ac18393416227a0afb805b1923b88a3aed308966ccc3f1badf61d4e2'),
  '1.16.4': ('net/fabricmc/intermediary/1.16.4/intermediary-1.16.4.jar', 406368, 'd973debe0878c33c06393d896c8c1905121166e02b77ab85b54c50e896ea9e33'),
  '1.16.3': ('net/fabricmc/intermediary/1.16.3/intermediary-1.16.3.jar', 404386, 'e26cf0c4a32e0555b0a5494d556951cc545ecd7c4d822c7e57fb5673a22624ad'),
  '1.16.2': ('net/fabricmc/intermediary/1.16.2/intermediary-1.16.2.jar', 404364, 'c34780e171797f21ecd17a5c28c9670fbafc34da8c80c3da7ba65547f0c1c941'),
  '1.16.1': ('net/fabricmc/intermediary/1.16.1/intermediary-1.16.1.jar', 396588, '11a04e6faa68d9b9ac5c499e6382e0223b83ee95635a07b9b190ea0ac4b20df6'),
  '1.16': ('net/fabricmc/intermediary/1.16/intermediary-1.16.jar', 396588, 'a1c5ecde1a86c89a6d653dd8fd18ea840592609decfb242ce6921d3d2742b1b9'),
  '1.15.2': ('net/fabricmc/intermediary/1.15.2/intermediary-1.15.2.jar', 354863, '39733282ac7ea8010506abbec1c143522a812cde1cd4903a0d8b88ced9f64205'),
  '1.15.1': ('net/fabricmc/intermediary/1.15.1/intermediary-1.15.1.jar', 353947, '653fa940ff9f075cf1f83af04f92d51342735d10e93c2f630565ae505d69f1a9'),
  '1.15': ('net/fabricmc/intermediary/1.15/intermediary-1.15.jar', 353940, '5c8cc27b721109079f7cf146e74109f75e700896b9d2cddd7f511fdaec678499'),
  '1.14.4': ('net/fabricmc/intermediary/1.14.4/intermediary-1.14.4.jar', 336764, '4a04f2966028194e33a45f0ca89b15d4595ecde4f0ac5e845aec46e7f7f3a44f'),
  '1.14.3': ('net/fabricmc/intermediary/1.14.3/intermediary-1.14.3.jar', 318947, '22fa72b7c4d6e55d2c04e5d713995fcc9d0798e352b1348e16072673baec24ce'),
  '1.14.2': ('net/fabricmc/intermediary/1.14.2/intermediary-1.14.2.jar', 293632, 'd870d315d71bd344f56f27a91dd855e63bf5f05f45124081917224520b1476a6'),
  '1.14.1': ('net/fabricmc/intermediary/1.14.1/intermediary-1.14.1.jar', 293210, 'dba29df6bee6a55390d5dd3754397048456d0037fdefbb921bbf157da9f95fb8'),
  '1.14': ('net/fabricmc/intermediary/1.14/intermediary-1.14.jar', 292028, 'c33b213dc5bf826430f071bfc3d8c2f4a22ab5e284628fb6eb51174c9bab723a'),
  '1.21.11': ('net/fabricmc/intermediary/1.21.11/intermediary-1.21.11.jar', 797685,
    '886da9b21bf26b24a18960ec868612630821f161d7e8b23cd64bbaa51298cabc'),
  '1.21.10': ('net/fabricmc/intermediary/1.21.10/intermediary-1.21.10.jar', 778652,
    'd11ecd24a935d06d5d84de6cea0680248f4fdb0af01c6356537f654d30b179d3'),
  '1.21.9': ('net/fabricmc/intermediary/1.21.9/intermediary-1.21.9.jar', 778632,
    'f967f700e22c700e08d112b1605f3f5974d9a77ad1edbe10880fd930f8e3e047'),
  '1.21.8': ('net/fabricmc/intermediary/1.21.8/intermediary-1.21.8.jar', 746437,
    '6e20d89719a0239ef93e9ee2548f1e45b61b186676d615127015474b06647395'),
  '1.21.7': ('net/fabricmc/intermediary/1.21.7/intermediary-1.21.7.jar', 746329,
    'a6e215edeb3a21fee3fb6e642b096afe6266a70dc51fd47c54ea524b16641376'),
  '1.21.6': ('net/fabricmc/intermediary/1.21.6/intermediary-1.21.6.jar', 746244,
    '6a5fe8a17708ea5a0d16e3ed9e91f8a77e8e1d5a4a251d96e6f6f0dd9de4c341'),
  '1.21.5': ('net/fabricmc/intermediary/1.21.5/intermediary-1.21.5.jar', 724686,
    '391a92396f2a3f8abbd6e8c67121cec374e5253189228370885939691812ec84'),
  '1.21.4': ('net/fabricmc/intermediary/1.21.4/intermediary-1.21.4.jar', 701826,
    '6aea9971d72e14f03f2c167ee2c24edd5eb0a59fc3eaedcbdf5c2ad0f0c36786'),
  '1.21.3': ('net/fabricmc/intermediary/1.21.3/intermediary-1.21.3.jar', 693060,
    'c595ab903ddac4472aac65bd9883b2fccf9095e1a6a62a52f4d7d0f79eaf730e'),
  '1.21.2': ('net/fabricmc/intermediary/1.21.2/intermediary-1.21.2.jar', 693026,
    'd484c72e9b4c010ad5be43122eebb4a90b32aedba64eb460d294f90f7f902f3a'),
  '1.21.1': ('net/fabricmc/intermediary/1.21.1/intermediary-1.21.1.jar', 657725,
    '6059157dfb4a536ec151697004f74f6004b7d346b289c2f89849e0e585aa36fa'),
  '1.21': ('net/fabricmc/intermediary/1.21/intermediary-1.21.jar', 657632,
    '922a24a6ba124abb8e8140647ee855fc643373a930b5e3363aacc0262e748da0'),
  '1.20.6': ('net/fabricmc/intermediary/1.20.6/intermediary-1.20.6.jar', 645866,
    '64c949a6c94a7d8559f494e6fa1ad551abe49acc00af4a237b5c1f9cd77124e2'),
  '1.20.5': ('net/fabricmc/intermediary/1.20.5/intermediary-1.20.5.jar', 645922,
    '9601c13ca19c06d4b37729010acc18fb30b0c52658336e5a541be5399b8ad286'),
  '1.20.4': ('net/fabricmc/intermediary/1.20.4/intermediary-1.20.4.jar', 608319,
    'e02f1f4f81d05de83bb253e2d75d78335c19edee803e34fc6eb4e834baaf8b46'),
  '1.20.3': ('net/fabricmc/intermediary/1.20.3/intermediary-1.20.3.jar', 608319,
    '716a6dee722d5db2f086a6d1640c903499621eb688c389e53f5742d99bc5fcc4'),
  '1.20.2': ('net/fabricmc/intermediary/1.20.2/intermediary-1.20.2.jar', 586928,
    'eb7292226a6a3c07e3545898ee463f7990eb6c840a5971a8a5e73804c84d7e67'),
  '1.20.1': ('net/fabricmc/intermediary/1.20.1/intermediary-1.20.1.jar', 573365,
    'caa3fd87dd353fc826a109a2d16f886d6519b47422e3a77cfa0ba8be5829a21e'),
  '1.20': ('net/fabricmc/intermediary/1.20/intermediary-1.20.jar', 573310,
    '297816a8f98570a5f502a530fb6af121a1725835a02c09baeeff8d5ac3fe24cd'),
  '1.19.4': ('net/fabricmc/intermediary/1.19.4/intermediary-1.19.4.jar', 561002,
    'c18dfa919ef8539a679682be9db2534c7cea95ec841b5dc488625aa03be05b36'),
  '1.19.3': ('net/fabricmc/intermediary/1.19.3/intermediary-1.19.3.jar', 540855,
    'ae08eb459342986c4af0dc664e7224710105c57c19b4d9e693cb436afc30c658'),
  '1.19.2': ('net/fabricmc/intermediary/1.19.2/intermediary-1.19.2.jar', 519553,
    'a98525d120f1fca94c224253ebf6f0206a0e401f1797139c40977cc6bdf58e07'),
  '1.19.1': ('net/fabricmc/intermediary/1.19.1/intermediary-1.19.1.jar', 519459,
    '4a50aa4d904d59258581c2907c914dd336a33167af4b10b03aaf73aa51cfc620'),
  '1.19': ('net/fabricmc/intermediary/1.19/intermediary-1.19.jar', 510312,
    '38a68bc3395ee20e602d8cefdb1900310dead225fde16a95e4d7faf58b15684d'),
};

const hashed = <String,Library>{
  '1.18.2': ('org/quiltmc/hashed/1.18.2/hashed-1.18.2.jar', 675189, 'c4beae0c132d134709e0c9e8915bb15671fc92c6a4b30763b1bca54819f55e89'),
  '1.18.1': ('org/quiltmc/hashed/1.18.1/hashed-1.18.1.jar', 664372, '6bf4213d392ffb051e0703ff5b6f6cd08588bdb476bb6fa8d62befa014b38f4e'),
  '1.18': ('org/quiltmc/hashed/1.18/hashed-1.18.jar', 664337, 'c259c3097861c4cc3c49f85192406390e644082c31bced98892866336c778c75'),
  '1.17.1': ('org/quiltmc/hashed/1.17.1/hashed-1.17.1.jar', 642450, 'bc18f66bbb000a290cc157f4bf8fc3ff2905eb8caeb4c3d0f8969d04ae9cfa66'),
  '1.17': ('org/quiltmc/hashed/1.17/hashed-1.17.jar', 641733, '7bbb0976f63f337a6cf4538e8640ae81d85cf944b434b5fdcb7741653d995947'),
  '1.16.5': ('org/quiltmc/hashed/1.16.5/hashed-1.16.5.jar', 543337, '49905c587d537f788891b69f4d676448d2c9302497ded7d728351e6cded37c0c'),
  '1.16.4': ('org/quiltmc/hashed/1.16.4/hashed-1.16.4.jar', 543322, 'a39536507fb22d4b5f3f54292ec7dac456c8151136581599804ac439a8bed4ad'),
  '1.16.3': ('org/quiltmc/hashed/1.16.3/hashed-1.16.3.jar', 540699, 'd4760fc7f37c04e83c836cc764d6b8a87acd5ab612c809b47a21222b4ccaf3ee'),
  '1.16.2': ('org/quiltmc/hashed/1.16.2/hashed-1.16.2.jar', 540667, 'b0dcfba03c2dc576a6f67b1a2e93424a760ce85bcc9ce8bd5707ed1ecd093c8b'),
  '1.16.1': ('org/quiltmc/hashed/1.16.1/hashed-1.16.1.jar', 530075, '51d87cb1e3b44f3a6176cad292ff25f54fd95478afb67b23875abc7d84877253'),
  '1.16': ('org/quiltmc/hashed/1.16/hashed-1.16.jar', 530075, '6860fdb79f648611c30b198c7b751083f97b0b8859dd42e3fe330debd7bed0b1'),
  '1.15.2': ('org/quiltmc/hashed/1.15.2/hashed-1.15.2.jar', 463555, '5da05b13658ac4d00cdf54ddf1679f4488aa0bc3a7b0ca5ca8f2a791afdc8309'),
  '1.15.1': ('org/quiltmc/hashed/1.15.1/hashed-1.15.1.jar', 462519, '273bfc39f60c1021cd1e04327757625be7e8054c25d7b6e1017878772858b5c9'),
  '1.15': ('org/quiltmc/hashed/1.15/hashed-1.15.jar', 462500, 'c32f981d8097b881ad2dfbbf9a47978b3bb3d8aded64cb871d127e1bf170147e'),
  '1.14.4': ('org/quiltmc/hashed/1.14.4/hashed-1.14.4.jar', 438242, '69c1d7aace9639e6c114a2cc2387e038d253302afbc4575a0b29ea6d30353e27'),
  '1.21.11': ('org/quiltmc/hashed/1.21.11/hashed-1.21.11.jar', 1103658,
    'd76039d601a0c54cbe401a0e27c65caff83af31740d0ee021a094f10bb09eaef'),
  '1.21.10': ('org/quiltmc/hashed/1.21.10/hashed-1.21.10.jar', 1076960,
    '9afebc22342676de9a00328270ead2743ef70744b9ca62787aa613e1d85ebac8'),
  '1.21.9': ('org/quiltmc/hashed/1.21.9/hashed-1.21.9.jar', 1076928,
    '04bd0d3891d5090ff7aa527dcb211a1e0b5cd7ccfa63a47467981a9ab75fa06b'),
  '1.21.8': ('org/quiltmc/hashed/1.21.8/hashed-1.21.8.jar', 1033090,
    '9534eb669ceba40034d66b141cfbdb21390c7c12c77bf7d32613a5dea4050ceb'),
  '1.21.7': ('org/quiltmc/hashed/1.21.7/hashed-1.21.7.jar', 1032960,
    '2365f28c0f6703d4df70e34e9b2fe2fcf4ad44555c4c69125ce1fd7c2dd34619'),
  '1.21.6': ('org/quiltmc/hashed/1.21.6/hashed-1.21.6.jar', 1032857,
    '03a59611ccacbfca887b0d7de50d1761f0d3f90d32553bb1eb497c3048fb67e3'),
  '1.21.5': ('org/quiltmc/hashed/1.21.5/hashed-1.21.5.jar', 1004033,
    'ee456b0451e6d62281111a31aab1137dfd9c27ec607597e38e620cc8953451bf'),
  '1.21.4': ('org/quiltmc/hashed/1.21.4/hashed-1.21.4.jar', 973587,
    '616a782cf6123bdc82e528ecc6df4e6f57ef4d5ef4d3145752dfbcfd8c3605b7'),
  '1.21.3': ('org/quiltmc/hashed/1.21.3/hashed-1.21.3.jar', 962088,
    '1d0d76d368f48e7ecd9eb753e85bd54abb17d04ff8b470c4c76f3d65181f55b6'),
  '1.21.2': ('org/quiltmc/hashed/1.21.2/hashed-1.21.2.jar', 962123,
    '6dc624a95ac2e83b8cfd4312fe9afacf95a849f06f7b7633418b3933a3b7f71c'),
  '1.21.1': ('org/quiltmc/hashed/1.21.1/hashed-1.21.1.jar', 913310,
    'efb6f3a6b82d9a8d30ca5d4fce2a699347bd8fb0fe21d0734107d159ed9324cb'),
  '1.21': ('org/quiltmc/hashed/1.21/hashed-1.21.jar', 913192,
    '2a3e501eeb7979b225cdfc1214c1dbb81997cc22739fc7b21dd5f1fff29a759c'),
  '1.20.6': ('org/quiltmc/hashed/1.20.6/hashed-1.20.6.jar', 897066,
    '530baadc4faef3adfc530903e1f5f388f411adc1a08afc0df7ce21ba40304cd8'),
  '1.20.5': ('org/quiltmc/hashed/1.20.5/hashed-1.20.5.jar', 897072,
    '1d06876aeefda68b1e408302307c7972deeda4d92f9b5b32777f573d58a39e53'),
  '1.20.4': ('org/quiltmc/hashed/1.20.4/hashed-1.20.4.jar', 847209,
    '5a07156425cbf63232bec644ca94f1e3fd981d34666c7f09cdceab3562a414d7'),
  '1.20.3': ('org/quiltmc/hashed/1.20.3/hashed-1.20.3.jar', 847209,
    '5eee508fcc156030f3937e39712a8d0332a61cb58ab2ac632b7d80467ff37d39'),
  '1.20.2': ('org/quiltmc/hashed/1.20.2/hashed-1.20.2.jar', 817185,
    '5d2e253c95a2143701bc8b63f9517954a264730523f06b5f37569907981a98e3'),
  '1.20.1': ('org/quiltmc/hashed/1.20.1/hashed-1.20.1.jar', 798778,
    'd2ab4201725967733660c28af7a296c9a4bf86b3a62ac2a9cebedd26bd06bf16'),
  '1.20': ('org/quiltmc/hashed/1.20/hashed-1.20.jar', 798706,
    'cc0dfb1f90ed7c1e2b1ec910a29a03374d0baf3251752dec63e30bb7c2d0280e'),
  '1.19.4': ('org/quiltmc/hashed/1.19.4/hashed-1.19.4.jar', 781863,
    '7f8c0bf608676497be3eeb2202e2de892715bd0889d769bb5262a11e391e0536'),
  '1.19.3': ('org/quiltmc/hashed/1.19.3/hashed-1.19.3.jar', 754142,
    '48c47d4886bf90ad7235f052e2ff643356415e1f0439e95ff3e3b29f81753e01'),
  '1.19.2': ('org/quiltmc/hashed/1.19.2/hashed-1.19.2.jar', 725834,
    '087707036afce139dd28dc43892f989b04934be7cc704681c120471e2661adb2'),
  '1.19.1': ('org/quiltmc/hashed/1.19.1/hashed-1.19.1.jar', 725720,
    '0e2a3155687d90e06cf6846d562d05b679c71b1424095da2600f56e7b257f3f5'),
  '1.19': ('org/quiltmc/hashed/1.19/hashed-1.19.jar', 713437,
    '8876dcda5664002bae6bfcc74bc6d9ad3a19f006745aa26cbcb9a9a61d9d470d'),
};


List<Library> loaderLibraries(String game, String loader) {
  if (loader=='ornithe' && loadersFor(game).containsKey(loader)) {
    return [...fabricLibraries,ornitheMappings[game]!];
  }
  if (loader=='legacyfabric' && loadersFor(game).containsKey(loader)) {
    return [...fabricLibraries,legacyMappings[game]!];
  }
  if (!loadersFor(game).containsKey(loader) || !loaders.containsKey(loader)) {
    throw const LaunchPlanFailure('不支持此版本与加载器组合');
  }
  if (java25Games.contains(game)) {
    return loader=='quilt' ? quiltLibraries25[quiltProfiles25[game]!.first]! : newFabricLibraries;
  }
  if (snapshotMappings.containsKey(game)) return [...newFabricLibraries,intermediary[game]!];
  return [
    if (loader == 'quilt') ...[...quiltLibraries, hashed[game]!]
    else if(modernFabric(game)) ...currentFabricLibraries else ...fabricLibraries,
    if (!java25Games.contains(game)) intermediary[game]!,
  ];
}

Future<List<Library>> versionLibraries(String game, String loader, String revision) async {
  if (revision.isEmpty) return loaderLibraries(game, loader);
  if (loader=='ornithe' && loaderVersions(game,loader).contains(revision)) {
    return [...(revision=='0.18.4'?currentFabricLibraries:fabricLibraries),ornitheMappings[game]!];
  }
  if (loader=='legacyfabric' && loaderVersions(game,loader).contains(revision)) {
    return [...(revision=='0.18.4'?currentFabricLibraries:fabricLibraries),legacyMappings[game]!];
  }
  if (!loaders.containsKey(loader) || !loaderVersions(game, loader).contains(revision)) {
    throw const LaunchPlanFailure('未适配的加载器版本');
  }
  if (loader=='quilt' && quiltProfiles25.containsKey(game)) return quiltLibraries25[revision]!;
  if (revision == loaderVersions(game, loader).first) return loaderLibraries(game, loader);
  if (loader == 'fabric' && revision == '0.18.4') {
    return [...currentFabricLibraries, intermediary[game]!];
  }
  final data = jsonDecode(await rootBundle.loadString('assets/forge/loader-builds.json')) as Map;
  final files = data[loader][revision] as List;
  return [
    for (final f in files) (f[0] as String, f[1] as int, f[2] as String),
    if (loader == 'quilt') hashed[game]!,
    if (!java25Games.contains(game)) intermediary[game]!,
  ];
}

// Requests deliberately reject redirects. The old maven.legacyfabric.net
// address redirects to this repository, including the /legacyfabric prefix.
Uri loaderLibraryUri(String path) {
  if (path.startsWith('net/minecraft/launchwrapper/')) return Uri.https('libraries.minecraft.net','/$path');
  if (path.startsWith('net/ornithemc/')) {
    return Uri.https('maven.ornithemc.net', '/releases/$path');
  }
  if (path.startsWith('net/legacyfabric/')) {
    return Uri.https('repo.legacyfabric.net', '/legacyfabric/$path');
  }
  if (path.startsWith('org/quiltmc/')) {
    return Uri.https('maven.quiltmc.org', '/repository/release/$path');
  }
  return Uri.https('maven.fabricmc.net', '/$path');
}

Future<List<String>> prepareLoader(String game, String loader, Directory root,
    http.Client client, void Function(String) progress, {String revision = ''}) async {
  if (loader == "liteloader" || loader == "forge" || loader == "neoforge") return prepareForge(game,loader,root,client,progress,revision:revision);
  final libraries = loader=='optifine' && launchTargets(game).containsKey(loader) && revision.isEmpty
      ? const <Library>[('net/minecraft/launchwrapper/1.12/launchwrapper-1.12.jar',32999,
          '57f402b626d16cc2705bf2a37add7adbb074f0ca3b3102fa6e23aa303dae682f')]
      : await versionLibraries(game, loader, revision);
  final title = loaderLabel(game,loader,revision);
  final classpath = <String>[];
  var needsProfileCheck = newKnotTarget(game,loader);
  for (final (path, size, hash) in libraries) {
    progress('校验 $title ${classpath.length + 1}/${libraries.length}');
    final file = File('${root.path}/libraries/$path');
    Future<bool> verified(File f) async => await f.exists() && await f.length() == size &&
        (await sha256.bind(f.openRead()).first).toString() == hash;
    if (!await verified(file)) {
      // Never contact a metadata service when the complete instance is cached.
      if (needsProfileCheck) {
        progress('核对 $game 的 $title 发行与依赖');
        try {
          await checkKnotProfile(client,game,loader,revision.isEmpty
              ? loaderVersions(game,loader).first : revision,libraries.map((lib)=>lib.$1));
          needsProfileCheck=false;
        } on FormatException catch (error) {
          throw LaunchPlanFailure('$title 发行校验失败，${error.message}。未安装新组件。');
        } on Exception {
          throw LaunchPlanFailure('暂时无法核实 $title 发行信息，请稍后重试。');
        }
      }
      await file.parent.create(recursive:true);
      final stage = await file.parent.createTemp('.loader-');
      try {
        final uri = loaderLibraryUri(path);
        final request = http.Request('GET',uri)..followRedirects=false;
        final response = await client.send(request).timeout(const Duration(seconds:30));
        final part = File('${stage.path}/library');
        final sink = part.openWrite();
        try {
          var bytes = 0;
          await for (final chunk in response.stream.timeout(const Duration(seconds:30))) {
            bytes += chunk.length;
            if (response.statusCode != 200 || bytes > size) throw const FormatException();
            sink.add(chunk);
          }
        } finally {
          await sink.close();
        }
        if (response.statusCode != 200 || !await verified(part)) throw const FormatException();
        await part.rename(file.path);
      } catch (_) {
        throw LaunchPlanFailure('$title 组件下载或校验失败，请联网重试。原版实例不受影响。');
      } finally {
        await stage.delete(recursive:true);
      }
    }
    classpath.add(await file.resolveSymbolicLinks());
  }
  return classpath;
}
