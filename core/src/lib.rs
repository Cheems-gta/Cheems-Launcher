use serde::{Deserialize, Serialize};

pub const MANIFEST_URL: &str = "https://piston-meta.mojang.com/mc/game/version_manifest_v2.json";
#[derive(Debug, Deserialize, Serialize)]
pub struct Manifest { pub latest: Latest, pub versions: Vec<Version> }
#[derive(Debug, Deserialize, Serialize)]
pub struct Latest { pub release: String, pub snapshot: String }
#[derive(Debug, Deserialize, Serialize)]
pub struct Version {
    pub id: String,
    #[serde(rename = "type")] pub kind: String,
    pub url: String,
    pub sha1: String,
    #[serde(rename = "releaseTime")] pub release_time: String,
}
pub fn parse_manifest(input: &str) -> Result<Manifest, serde_json::Error> { serde_json::from_str(input) }
impl Manifest {
    pub fn search(&self, query: &str, releases_only: bool) -> Vec<&Version> {
        let q = query.trim().to_lowercase();
        self.versions.iter().filter(|v| (!releases_only || v.kind == "release") && v.id.to_lowercase().contains(&q)).collect()
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn filters_versions() {
        let m = parse_manifest(r#"{"latest":{"release":"1.21","snapshot":"24w01a"},"versions":[{"id":"1.21","type":"release","url":"https://example.com/a","sha1":"a","releaseTime":"2024-01-01"},{"id":"24w01a","type":"snapshot","url":"https://example.com/b","sha1":"b","releaseTime":"2024-01-02"}]}"#).unwrap();
        assert_eq!(m.search("", true).len(), 1);
        assert_eq!(m.search("24W", false)[0].id, "24w01a");
        assert!(parse_manifest("{}").is_err());
    }
}
