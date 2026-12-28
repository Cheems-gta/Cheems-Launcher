// Stable releases and publisher-tested Forge revisions from https://optifine.net/downloads.
// Only metadata. The user supplies the JAR from the publisher.
const optiFineFiles = <String,Map<String,String>>{
  '1.21.11': {
    'OptiFine_1.21.11_HD_U_J9.jar': 'Forge 61.0.8',
    'OptiFine_1.21.11_HD_U_J8.jar': 'Forge 61.0.7',
  },
  '1.21.4': {
    'OptiFine_1.21.4_HD_U_J3.jar': 'Forge 54.0.34',
  },
  '1.21.3': {
    'OptiFine_1.21.3_HD_U_J2.jar': 'Forge 53.0.25',
  },
  '1.21.1': {
    'OptiFine_1.21.1_HD_U_J1.jar': 'Forge 52.0.16',
  },
  '1.20.4': {
    'OptiFine_1.20.4_HD_U_I7.jar': 'Forge 49.0.31',
  },
  '1.20.1': {
    'OptiFine_1.20.1_HD_U_I6.jar': 'Forge 47.2.18',
    'OptiFine_1.20.1_HD_U_I5.jar': 'Forge 47.0.35',
  },
  '1.19.4': {
    'OptiFine_1.19.4_HD_U_I4.jar': 'Forge 45.1.0',
    'OptiFine_1.19.4_HD_U_I3.jar': 'Forge 45.0.23',
  },
  '1.19.3': {
    'OptiFine_1.19.3_HD_U_I3.jar': 'Forge 44.1.23',
  },
  '1.19.2': {
    'OptiFine_1.19.2_HD_U_I2.jar': 'Forge 43.2.14',
    'OptiFine_1.19.2_HD_U_I1.jar': 'Forge 43.1.52',
    'OptiFine_1.19.2_HD_U_H9.jar': 'Forge 43.1.1',
  },
  '1.19.1': {
    'OptiFine_1.19.1_HD_U_H9.jar': 'Forge 42.0.9',
  },
  '1.12.2': {
    'OptiFine_1.12.2_HD_U_G5.jar': 'Forge 14.23.5.2847',
    'OptiFine_1.12.2_HD_U_F5.jar': 'Forge 14.23.5.2847',
  },
  '1.7.10': {
    'OptiFine_1.7.10_HD_U_E7.jar': 'Forge 10.13.4.1614-1.7.10',
  },
  '1.18': {
    'OptiFine_1.18_HD_U_H3.jar': 'Forge 38.0.14',
  },
  '1.18.1': {
    'OptiFine_1.18.1_HD_U_H6.jar': 'Forge 39.1.0',
  },
  '1.18.2': {
    'OptiFine_1.18.2_HD_U_H9.jar': 'Forge 40.2.9',
  },
  '1.19': {
    'OptiFine_1.19_HD_U_H9.jar': 'Forge 41.1.0',
    'OptiFine_1.19_HD_U_H8.jar': 'Forge 41.0.63',
  },
};

const forgeOptiFineSha256 = <String,String>{
  'OptiFine_1.21.4_HD_U_J3.jar': 'db8a1c508ecb3f89ae8f7b69ae25c78cbdb3d31131c4f789ffae50e2047be1d3',
  'OptiFine_1.21.3_HD_U_J2.jar': '3916aadff6fd8814f93d5ca0fddf4921f67772737b1208099b1debaeb671667b',
  'OptiFine_1.21.1_HD_U_J1.jar': 'db6d2d14db0009bdea2d8f848e5cb55aac52b555e8e50506dbf7876755b79082',
  'OptiFine_1.21.11_HD_U_J9.jar': '63a60c48b3370920e96d4c32570d7154d17b3a86654c4f1d1df418be668d3903',
  'OptiFine_1.21.11_HD_U_J8.jar': '2cc4c88fdd784e6e2b318252f0da65e4e0b67b6e66f9a9e5366fa8ca8e3128ad',
  'OptiFine_1.20.4_HD_U_I7.jar': '2470895443a4678d66bc39158fca6775343b6d1aa6e332bd8229892d1a2bfffd',
  'OptiFine_1.20.1_HD_U_I6.jar': '0b67cb670aedf2e55a982f3d52b6d53e46791a0c984aa1d2ee58100fc9bfc650',
  'OptiFine_1.20.1_HD_U_I5.jar': '37cb78b80ae24dd4d2d444afd1db5f15c33bfdc5263e64024be59ef16868d357',
  'OptiFine_1.19_HD_U_H9.jar': '501df4cc3765d41092790d9d8607463c71dae0911d17496f3ac2640d1edff2a7',
  'OptiFine_1.19_HD_U_H8.jar': '0a54003a84e8ba3fb1033c52fa7af3282db2e0f54d1eb552ecdaff4505a002be',
  'OptiFine_1.19.4_HD_U_I4.jar': '2c010bcae341cf1003c194a4b566a0cb0c8dff2443d2f9fbd9e7a2d9abc8af6a',
  'OptiFine_1.19.4_HD_U_I3.jar': '1b3d2639b14a6c08fa75007567118b50d54e52c16ee760884e82851b4480993e',
  'OptiFine_1.19.3_HD_U_I3.jar': '3b9284e43a26c263fce4f40aa8742682a9575ead5f87aa355e0633a545e0af97',
  'OptiFine_1.19.2_HD_U_I2.jar': 'afeb3154848b419ea624cd34e3cb8d5240a63ed4316084fda4aa5092eb87904e',
  'OptiFine_1.19.2_HD_U_I1.jar': 'c2ba69bf0b2c7408d935d7714391d05b057d5b10dfaf5bfd5cbaf4e2b0c87a9a',
  'OptiFine_1.19.2_HD_U_H9.jar': 'bd13cf247ca4883726b65d47ec0d4e79b08a48b5c2deb7fae825ab7f224acff7',
  'OptiFine_1.19.1_HD_U_H9.jar': '925ad0440430919006995d39d7930b2a7df7ac6f66546df5a042b181461caadc',
  'OptiFine_1.12.2_HD_U_F5.jar': 'fc70db439793b257228ad50dbb497dd50e33c3e08f7d0d6b2bba3a7d7c349619',
  'OptiFine_1.12.2_HD_U_G5.jar': '3b0006797771feb97f2d0d2908ae7c9a78cefb2e730af1c2e85d08a839ba271e',
  'OptiFine_1.18.1_HD_U_H6.jar': 'da27d9fbe66c87ba6f4cf065ac3c2b9f687e558b66ade817c341670386a6085a',
  'OptiFine_1.18.2_HD_U_H9.jar': 'bd730a7e091d1be919a19a45f5efca2c0096e182fe4f02cea02a7b094f34c151',
  'OptiFine_1.18_HD_U_H3.jar': '6be7b5074d23c887ae82201433bab04f2f65d9d19f337510354a12892b8ff887',
  'OptiFine_1.7.10_HD_U_E7.jar': '8bcd9d83de001a0591f498105f369f070c47d2c9192774d5a5b69f646e44fab4',
};
