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
  'OptiFine_1.12.2_HD_U_F5.jar': 'fc70db439793b257228ad50dbb497dd50e33c3e08f7d0d6b2bba3a7d7c349619',
  'OptiFine_1.12.2_HD_U_G5.jar': '3b0006797771feb97f2d0d2908ae7c9a78cefb2e730af1c2e85d08a839ba271e',
  'OptiFine_1.18.1_HD_U_H6.jar': 'da27d9fbe66c87ba6f4cf065ac3c2b9f687e558b66ade817c341670386a6085a',
  'OptiFine_1.18.2_HD_U_H9.jar': 'bd730a7e091d1be919a19a45f5efca2c0096e182fe4f02cea02a7b094f34c151',
  'OptiFine_1.18_HD_U_H3.jar': '6be7b5074d23c887ae82201433bab04f2f65d9d19f337510354a12892b8ff887',
  'OptiFine_1.7.10_HD_U_E7.jar': '8bcd9d83de001a0591f498105f369f070c47d2c9192774d5a5b69f646e44fab4',
};
