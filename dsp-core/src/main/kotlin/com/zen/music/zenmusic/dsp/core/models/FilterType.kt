// Bv-Music · vorlon-dev

package com.zen.music.Bv-Music.dsp.core.models

import kotlinx.serialization.Serializable

@Serializable
enum class FilterType {
  PK,
  LSC,
  HSC,
  LPQ,
  HPQ
}
