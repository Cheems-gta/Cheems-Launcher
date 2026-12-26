import 'ornithe_pins.dart';
import 'verified_legacy.dart';
// Verified against meta.fabricmc.net and maven.legacyfabric.net.
// New unobfuscated clients use Knot without an intermediary mapping.
const newFabricLibraries = [
  ('org/ow2/asm/asm/9.10.1/asm-9.10.1.jar', 126151, 'ed825d10ab1399c8c0cb669e688cf0c8c82629b4c8399b58352b68e92ca10fcb'),
  ('org/ow2/asm/asm-analysis/9.10.1/asm-analysis-9.10.1.jar', 35140, 'dede75a21306b65974ecd8f87114ff6970f09fb794157a4ca09ab25c888c2bfc'),
  ('org/ow2/asm/asm-commons/9.10.1/asm-commons-9.10.1.jar', 74840, '6d0abefb7cbf972ea16edb37ec14835372505063a45f976ab7ea889ed9497895'),
  ('org/ow2/asm/asm-tree/9.10.1/asm-tree-9.10.1.jar', 51958, '3dfb0d5b6a106cd40b5b250e39935fbf2f927f4477546a5369a3ac609cf0506b'),
  ('org/ow2/asm/asm-util/9.10.1/asm-util-9.10.1.jar', 95628, '1bb99d091fba2597dc6d51193e9bbcf0d8447e7ed96bd8f0198b18152f09655c'),
  ('net/fabricmc/sponge-mixin/0.17.5+mixin.0.8.7/sponge-mixin-0.17.5+mixin.0.8.7.jar', 1551593, '03f0065023bfc3045d71bfb99872451d9ad5a0800a5a0dac34ab8c7d5c134f5d'),
  ('net/fabricmc/fabric-loader/0.20.1/fabric-loader-0.20.1.jar', 1988880, 'd0c5a082e07410aaff9de7ab196aa6b4236002870f9ba3ad5c1260fcce5110ad'),
];

const legacyMappings = {
  ...legacyfabricAdditions,
  '1.13.2': ('net/legacyfabric/intermediary/1.13.2/intermediary-1.13.2.jar', 259407, 'dc0bbb600093c29c6b602bac4c3339694ada86557c777977039ca2bedbe079ad'),
  '1.12.2': ('net/legacyfabric/intermediary/1.12.2/intermediary-1.12.2.jar', 198260, 'f980d52f1ba8be6803c76a5582a86b46052432ba213d485e22e3dd6eed8506df'),
  '1.11.2': ('net/legacyfabric/intermediary/1.11.2/intermediary-1.11.2.jar', 182570, '5ad859e145d0a1736573464f94b5cd79a0f8847d31b460fa064d1bdfd67b2d31'),
  '1.10.2': ('net/legacyfabric/intermediary/1.10.2/intermediary-1.10.2.jar', 177157, '104a131c71185f420b198e2088aa7ba913fb8e565316aae9bdc1e49b57f8794b'),
  '1.9.4': ('net/legacyfabric/intermediary/1.9.4/intermediary-1.9.4.jar', 173546, '3bf0c649328ab245804ce21a5b1db66e4ea0e9c53b323587e0b2158b3be84686'),
  '1.8.9': ('net/legacyfabric/intermediary/1.8.9/intermediary-1.8.9.jar', 150522, 'eb49f8288a1b5bcdd0f205db8577fc6a15b9287faaa919e1c9ce343cd15cd72c'),
  '1.8.8': ('net/legacyfabric/intermediary/1.8.8/intermediary-1.8.8.jar', 150442, '7ca5e303877caff0eecf8303ea0aad8b3728883ad8b2ca3985df6e56e91c1e76'),
  '1.8.7': ('net/legacyfabric/intermediary/1.8.7/intermediary-1.8.7.jar', 150328, 'dbe0b7bdbedc7b59914b089afd8117218ad4e23f6373acf9d1a1b27869494cb0'),
  '1.8.6': ('net/legacyfabric/intermediary/1.8.6/intermediary-1.8.6.jar', 150323, '400061a022e9f09e4730518c36db2a75b8d5e25781deb11f58817a5a6eb6d11f'),
  '1.8.5': ('net/legacyfabric/intermediary/1.8.5/intermediary-1.8.5.jar', 150364, 'acdf9fe7bb4a4b7e8a26fb06f04f626cbeeb3f0464e7f951ad00b537ff9ee7c7'),
  '1.8.4': ('net/legacyfabric/intermediary/1.8.4/intermediary-1.8.4.jar', 150316, '49665354bc0f278659a8615ce1e7433e5cc7af9fec078b225370b57ef0a52bf7'),
  '1.8.3': ('net/legacyfabric/intermediary/1.8.3/intermediary-1.8.3.jar', 150293, '4a5f8730131ebbe587449f201f45d486043b7fe6c8f02f399187f9eccf7e256f'),
  '1.8.2': ('net/legacyfabric/intermediary/1.8.2/intermediary-1.8.2.jar', 150293, '4a5f8730131ebbe587449f201f45d486043b7fe6c8f02f399187f9eccf7e256f'),
  '1.8.1': ('net/legacyfabric/intermediary/1.8.1/intermediary-1.8.1.jar', 147604, 'b18843082dd094afa86698d4c5499084706a783694bacb7cabb1dad492bfe58e'),
  '1.8': ('net/legacyfabric/intermediary/1.8/intermediary-1.8.jar', 147103, 'c5d4d7f57fede92d8344aa62949e7d9e873e7435767684cd7033c90d8bcfccff'),
  '1.7.10': ('net/legacyfabric/intermediary/1.7.10/intermediary-1.7.10.jar', 113936, 'ba6908f7b7bb627dfe26d6f6263befbb46b9d0fea18fbd3678e8bce21f099171'),
  '1.7.9': ('net/legacyfabric/intermediary/1.7.9/intermediary-1.7.9.jar', 116415, '5ae1f60277a855db5cf901db7128c60c67abcff47c5aa652997d24954dd6db73'),
  '1.7.8': ('net/legacyfabric/intermediary/1.7.8/intermediary-1.7.8.jar', 116430, 'e88e082a410c5e1cac9aac901b00535daef349fbb94051560bc67ea0a16456bf'),
  '1.7.7': ('net/legacyfabric/intermediary/1.7.7/intermediary-1.7.7.jar', 116336, '3fc101b881bdaee4bc41922b0b4057ccae54f5b739c3fd91afda11cd76e8c1de'),
  '1.7.6': ('net/legacyfabric/intermediary/1.7.6/intermediary-1.7.6.jar', 116330, '644d230c55e3d01e86168951e02378738dd23688999726f59782107c0df83879'),
  '1.7.5': ('net/legacyfabric/intermediary/1.7.5/intermediary-1.7.5.jar', 114005, 'f92669ce566c4d543b366b129c393ee23d50a6f2644583d9bdd08401ca9decf7'),
  '1.7.4': ('net/legacyfabric/intermediary/1.7.4/intermediary-1.7.4.jar', 113113, '1f722892fdc1c3696fa60a76045113d4de6e2eaf53c2290a6020f7aca69525fb'),
  '1.7.3': ('net/legacyfabric/intermediary/1.7.3/intermediary-1.7.3.jar', 113089, '4da43103e805d9a82d11af2d7269fde1071983131b9c593f4126759a70fc2d13'),
};

// Ornithe Gen 1 uses Calamus, not Legacy Fabric intermediary names.
// Verified upstream Fabric loader profiles and mapping JAR hashes, see audit/check-ornithe.py.
const ornitheMappings = {
  ...extraOrnithe,
  ...ornitheAdditions,
  '1.13': ('net/ornithemc/calamus-intermediary/1.13/calamus-intermediary-1.13.jar', 348452, 'a98a31182e6413e2d56689ceb7d636a09422db1cfda7c6d100de6a52e7e33da7'),
  '1.11.1': ('net/ornithemc/calamus-intermediary/1.11.1/calamus-intermediary-1.11.1.jar', 247991, 'fc32d69b8625fce8f55373f1e53ba8157189b6e7494f64b8c4293029ae33f139'),
  '1.9.1': ('net/ornithemc/calamus-intermediary/1.9.1/calamus-intermediary-1.9.1.jar', 236737, '7d97e1f57d60bc34f8ee6b56affb1a66d454a7cd470a1fbaf88c40fab36e33b0'),
  '1.9.2': ('net/ornithemc/calamus-intermediary/1.9.2/calamus-intermediary-1.9.2.jar', 236738, '8914f48ca2537e94ea53616050cec633ac3399c133ff5b213f92be8f2cb7554b'),
  '1.13.1': ('net/ornithemc/calamus-intermediary/1.13.1/calamus-intermediary-1.13.1.jar', 350786, 'f58e6a3e4a2a2de18337be99058921ff01194c2acaee3560bc6b09ee499306fa'),
  '1.10.1': ('net/ornithemc/calamus-intermediary/1.10.1/calamus-intermediary-1.10.1.jar', 241225, '557cd9551fbbf3f0aeb3a9d33e7a424fa6e441b85eaf968e59e7d946562da7bf'),
  '1.9.3': ('net/ornithemc/calamus-intermediary/1.9.3/calamus-intermediary-1.9.3.jar', 236578, 'b0b3f09b228689a2ff7894e05c5b94265fbe31d1976c0a27cd6e03f4ca7ae9c7'),
};
