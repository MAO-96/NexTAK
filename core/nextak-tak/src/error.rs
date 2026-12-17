use thiserror::Error;

/// CoT 解析與驗證錯誤。
///
/// 依 ADR-017，核心不產生使用者看得到的文字：`code()` 是給 UI 對照在地化訊息的錯誤碼，
/// `Display` 只是給開發者看的英文說明（記錄、除錯用）。
#[derive(Debug, Error, PartialEq)]
pub enum CotError {
    #[error("malformed XML: {0}")]
    Xml(String),
    #[error("missing <event> root element")]
    MissingEvent,
    #[error("<event> is missing required attribute: {0}")]
    MissingAttribute(&'static str),
    #[error("missing <point> element")]
    MissingPoint,
    #[error("invalid value for {name}: {value}")]
    InvalidValue { name: &'static str, value: String },
}

impl CotError {
    /// 穩定的錯誤碼，UI 以此對照 ARB 訊息（`apps/nextak/lib/core/cot_errors.dart`）。
    pub fn code(&self) -> &'static str {
        match self {
            CotError::Xml(_) => "COT_XML",
            CotError::MissingEvent => "COT_MISSING_EVENT",
            CotError::MissingAttribute(_) => "COT_MISSING_ATTRIBUTE",
            CotError::MissingPoint => "COT_MISSING_POINT",
            CotError::InvalidValue { .. } => "COT_INVALID_VALUE",
        }
    }
}

impl From<quick_xml::Error> for CotError {
    fn from(e: quick_xml::Error) -> Self {
        CotError::Xml(e.to_string())
    }
}

impl From<quick_xml::events::attributes::AttrError> for CotError {
    fn from(e: quick_xml::events::attributes::AttrError) -> Self {
        CotError::Xml(e.to_string())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn codes_are_stable_and_messages_english() {
        assert_eq!(CotError::MissingPoint.code(), "COT_MISSING_POINT");
        assert_eq!(
            CotError::InvalidValue {
                name: "lat",
                value: "x".into()
            }
            .code(),
            "COT_INVALID_VALUE"
        );
        assert!(CotError::MissingEvent.to_string().is_ascii());
    }
}
