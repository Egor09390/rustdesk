pub(super) enum RemoteAudioPolicy {
    Enabled,
    Muted,
    VoiceCallsOnly,
}

impl RemoteAudioPolicy {
    pub(super) fn from_preference(muted_default: bool, explicit_mute: Option<bool>) -> Self {
        match explicit_mute {
            Some(true) => Self::Muted,
            Some(false) => Self::Enabled,
            None if muted_default => Self::VoiceCallsOnly,
            None => Self::Enabled,
        }
    }

    pub(super) fn is_muted(&self) -> bool {
        !matches!(self, Self::Enabled)
    }

    pub(super) fn allows_playback(&self, voice_call_active: bool) -> bool {
        match self {
            Self::Enabled => true,
            Self::Muted => false,
            Self::VoiceCallsOnly => voice_call_active,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::RemoteAudioPolicy;

    #[test]
    fn muted_default_allows_only_an_accepted_voice_call() {
        let policy = RemoteAudioPolicy::from_preference(true, None);

        assert!(policy.is_muted());
        assert!(!policy.allows_playback(false));
        assert!(policy.allows_playback(true));
        assert!(!policy.allows_playback(false));
    }

    #[test]
    fn explicit_preferences_and_the_existing_unmuted_default_take_precedence() {
        let explicitly_muted = RemoteAudioPolicy::from_preference(true, Some(true));
        assert!(explicitly_muted.is_muted());
        assert!(!explicitly_muted.allows_playback(true));

        for policy in [
            RemoteAudioPolicy::from_preference(true, Some(false)),
            RemoteAudioPolicy::from_preference(false, None),
        ] {
            assert!(!policy.is_muted());
            assert!(policy.allows_playback(false));
        }
    }
}
