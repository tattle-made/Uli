defmodule UliCommunityWeb.CrowdsourceContributionsSearchParamsTest do
  use ExUnit.Case, async: true

  alias UliCommunityWeb.CrowdsourceContributionsSearchParams

  test "keeps a known sort from the URL" do
    params = CrowdsourceContributionsSearchParams.params_to_keyword_list(%{"sort" => "oldest"})
    assert Keyword.get(params, :sort) == "oldest"
  end

  test "treats an unknown sort in the URL as newest" do
    params = CrowdsourceContributionsSearchParams.params_to_keyword_list(%{"sort" => "foo"})
    assert Keyword.get(params, :sort) == "newest"
  end
end
